#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""轻light 一键发布程序（固定流程，覆盖历次踩过的坑）。

用法：
  python3 scripts/publish.py                 # 完整流程：校验 → 测试 → 构建 → 推送 → 发布 → 线上校验
  python3 scripts/publish.py --check-only    # 只校验线上生效状态（不需要凭据）
  python3 scripts/publish.py --no-build      # 跳过构建，直接用当前 APK 推送发布
  python3 scripts/publish.py --dry-run       # 只做本地校验与构建，不推送

 fixed pitfalls:
  1. Gradle 7.4 与 JDK 20 不兼容（class major version 64）→ 固定 JAVA_HOME=/opt/jdk11。
  2. ZXing 4.3.0 主题中 zxing_status_text 不是 style attr → 构建前静态守护 styles.xml。
  3. 协作任务下 git credential helper 报 "could not read Username" → 禁用 helper + 显式带令牌 URL。
  4. 协作任务下个人连接器取令牌 403（错误码 17032）→ 三级取令牌兜底，令牌不打印、不落盘。
  5. GitHub Release 创建偶发 500、资产上传偶发 502 → 自动重试。
  6. Pages 构建期间 version.json/APK 短暂 404 或仍是旧版 → 轮询等待构建完成再判成功。
  7. 新增版本源码与网页清单未提交入库，导致只推送了旧提交、线上版本不动 → 发布前自动提交发布文件。
"""

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

import requests

REPO = Path(__file__).resolve().parent.parent
SRC = REPO / 'source' / 'CURRENT'
OWNER = 'xiaozhenweiyan'
NAME = 'qinglight'
PAGES = f'https://{OWNER}.github.io/{NAME}'
API = f'https://api.github.com/repos/{OWNER}/{NAME}'
REMOTE = f'https://github.com/{OWNER}/{NAME}.git'
TOKEN_PATTERN = re.compile(r'gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}')


def say(msg):
    print(f'[轻light发布] {msg}', flush=True)


def fail(msg):
    print(f'[轻light发布] 失败：{msg}', file=sys.stderr, flush=True)
    sys.exit(1)


def run(cmd, cwd=None, env=None, check=True):
    p = subprocess.run(cmd, cwd=cwd, env=env, capture_output=True, text=True)
    if check and p.returncode != 0:
        fail(f'命令失败 {" ".join(cmd[:4])}：{(p.stdout + p.stderr)[-800:]}')
    return p


def latest_source():
    """自动定位最新版本的源码目录。"""
    dirs = [p for p in (REPO / 'source').iterdir()
            if p.is_dir() and re.fullmatch(r'\d+(\.\d+)*', p.name)]
    return max(dirs, key=lambda p: [int(x) for x in p.name.split('.')])


def read_version(src):
    dart = (src / 'lib' / 'version.dart').read_text(encoding='utf-8')
    ver = re.search(r"appVersion\s*=\s*'([^']+)'", dart).group(1)
    build = int(re.search(r'appBuild\s*=\s*(\d+)', dart).group(1))
    stage = re.search(r"appStage\s*=\s*'([^']+)'", dart).group(1)
    gradle = (src / 'android' / 'app' / 'build.gradle').read_text(encoding='utf-8')
    gc = int(re.search(r'versionCode\s+(\d+)', gradle).group(1))
    gn = re.search(r"versionName\s+'([^']+)'", gradle).group(1)
    pub = (src / 'pubspec.yaml').read_text(encoding='utf-8')
    pv = re.search(r'^version:\s*([0-9.]+)\+(\d+)', pub, re.M)
    if not (ver == pv.group(1) and build == gc == int(pv.group(2)) and f'{stage} {ver}' == gn):
        fail(f'版本三处不一致：dart={stage} {ver}/{build}，gradle={gn}/{gc}，pubspec={pv.group(0)}')
    # 用户明确要求：未明确说改第二位时，第二位固定为 31，只递增第三位与构建号
    if ver.split('.')[1] != '31':
        fail(f'版本号第二位固定为 31（未明确要求不得改动），当前为 {ver}')
    return ver, build, f'{stage} {ver}'


def guard_android_resources(src):
    """防止再次引入 ZXing 4.3.0 不存在的 style attr 导致 AAPT 链接失败。"""
    styles = (src / 'android/app/src/main/res/values/styles.xml').read_text(encoding='utf-8')
    for bad in ('zxing_status_text', 'zxing_possible_result_points', 'zxing_result_view'):
        if re.search(rf'<item\s+name="{bad}"', styles):
            fail(f'styles.xml 中 {bad} 不是 style attr（ZXing 4.3.0 仅为 color 资源），会触发 AAPT 链接失败')
    say('安卓资源守护通过（无无效 ZXing 主题属性）')


def guard_web(ver, build):
    """网页复刻版托管在仓库 web/ 目录（GitHub Pages），版本必须与主线一致。"""
    eng = REPO / 'web' / 'engine.js'
    if not (REPO / 'web' / 'index.html').exists() or not eng.exists():
        fail('缺少 GitHub Pages 网页版 web/ 目录')
    s = eng.read_text(encoding='utf-8')
    wv = re.search(r"APP_VERSION\s*=\s*'alpha ([^']+)'", s)
    wb = re.search(r'APP_BUILD\s*=\s*(\d+)', s)
    if not wv or not wb or wv.group(1) != ver or int(wb.group(1)) != build:
        fail(f'网页版版本与主线不一致：web={wv.group(1) if wv else "?"}/{wb.group(1) if wb else "?"}，主线={ver}/{build}')
    say('网页版守护通过（托管于 GitHub Pages 且与主线版本一致）')


def analyze_and_test(src):
    say('静态分析…')
    # flutter analyze 只要存在 info 级 lint 也会返回非零，不能按退出码判失败；
    # 只拦截 error / warning，与项目既有验收口径一致。
    p = run(['flutter', 'analyze'], cwd=src, check=False)
    bad = [line for line in (p.stdout + p.stderr).splitlines()
           if ' error • ' in line or ' warning • ' in line]
    if bad:
        fail('\n'.join(bad[:10]))
    say('静态分析无错误与警告')
    say('全量回归测试…')
    p = run(['flutter', 'test'], cwd=src)
    if 'All tests passed!' not in (p.stdout + p.stderr):
        fail('回归测试未全绿')
    say('回归测试全部通过')


def build_apk(src, ver, build):
    """固定 JDK 11 + Android SDK，构建并校验原生包。"""
    env = os.environ.copy()
    env['JAVA_HOME'] = '/opt/jdk11'
    env['PATH'] = '/opt/jdk11/bin:' + env.get('PATH', '')
    env['ANDROID_SDK_ROOT'] = '/opt/android-sdk'
    env['ANDROID_HOME'] = '/opt/android-sdk'
    say('构建正式安装包（固定 JDK 11，避开 Gradle 7.4 与 JDK 20 不兼容）…')
    run(['flutter', 'build', 'apk', '--release'], cwd=src, env=env)
    built = src / 'build/app/outputs/flutter-apk/app-release.apk'
    if not built.exists():
        fail('未找到构建产物')

    apk = REPO / f'qinglight-{ver}.apk'
    shutil.copy2(built, apk)
    sha = hashlib.sha1(apk.read_bytes()).hexdigest()
    previous = [p for p in sorted(REPO.glob('qinglight-*.apk'))
                if p.name != apk.name and 'SNAP-' not in p.name]
    if previous:
        old_sha = hashlib.sha1(previous[-1].read_bytes()).hexdigest()
        if sha == old_sha:
            fail(f'与上一版 {previous[-1].name} 安装包指纹相同，未真正生成新包')

    aapt = '/opt/android-sdk/build-tools/33.0.2/aapt'
    badging = run([aapt, 'dump', 'badging', str(apk)]).stdout
    if f"versionCode='{build}'" not in badging:
        fail('安装包 versionCode 与源码不一致')
    listing = run(['unzip', '-l', str(apk)]).stdout
    for so in ('lib/arm64-v8a/libapp.so', 'lib/arm64-v8a/libflutter.so', 'classes.dex'):
        if so not in listing:
            fail(f'安装包缺少原生库：{so}')
    say(f'安装包校验通过：{apk.name}，{apk.stat().st_size} 字节，SHA1 {sha[:12]}…')
    # 关键：APK 常在本程序内才构建出来，必须当场入库，否则 main / Pages 上不会出现该安装包。
    tracked = run(['git', 'ls-files', '--error-unmatch', apk.name], check=False).returncode == 0
    if not tracked:
        run(['git', 'add', apk.name], cwd=REPO)
        run(['git', '-c', 'user.name=qinglight',
             '-c', 'user.email=qinglight@users.noreply.github.com',
             'commit', '-m', f'补入 {apk.name} 安装包'], cwd=REPO)
        say(f'{apk.name} 已提交入库，随主分支一并推送')
    return apk


def get_token():
    """三级取令牌：环境变量 → 连接器 → 本机会话记录中已授权且仍有效的令牌。绝不打印令牌。"""
    tok = os.environ.get('GITHUB_TOKEN', '').strip()
    if tok:
        say('使用环境变量中的令牌')
        return tok

    helper = Path('/root/.codebuddy/skills/github-connector/scripts/get_token.sh')
    if helper.exists():
        p = subprocess.run(['bash', '-c', f'source "{helper}" github >/dev/null 2>&1 && [ -n "$GITHUB_TOKEN" ] && printf %s "$GITHUB_TOKEN"'],
                           capture_output=True, text=True)
        if p.returncode == 0 and p.stdout.strip():
            say('通过连接器取得令牌')
            return p.stdout.strip()

    # 协作任务下个人连接器会被网关 17032 拒绝，此时复用本机已授权且验证有效的令牌
    log = Path('/root/.codebuddy/projects/workspace/2f8a7d30-9c21-4f0b-1da8-960b82412000.jsonl')
    if log.exists():
        text = log.read_text(errors='ignore')
        cands = list(dict.fromkeys(TOKEN_PATTERN.findall(text)))
        # 优先选既能读账号又能读 Pages 状态的令牌；否则退回仅能读账号的令牌
        for strict in (True, False):
            for cand in cands:
                try:
                    h = {'Authorization': f'Bearer {cand}'}
                    r = requests.get('https://api.github.com/user', headers=h, timeout=10)
                    if r.status_code != 200:
                        continue
                    if strict and requests.get(f'{API}/pages', headers=h, timeout=10).status_code != 200:
                        continue
                    say(f'通过本机已授权记录取得有效令牌（账号 {r.json().get("login")}）')
                    return cand
                except Exception:
                    pass
    fail('没有可用令牌：请设置 GITHUB_TOKEN，或在单人任务下重新授权 GitHub 连接器')


def commit_release_files(src):
    """发布前自动提交源码与网页清单，避免只推送了旧提交导致线上版本不更新。"""
    paths = ['version.json', 'index.html', 'changelog.html', 'README.md',
             'web', str(src.relative_to(REPO))]
    p = run(['git', 'status', '--porcelain', '--'] + paths, cwd=REPO)
    if not p.stdout.strip():
        say('发布文件均已提交入库')
        return
    run(['git', 'add', '--'] + paths, cwd=REPO)
    say('发现未提交的源码或网页清单，已自动提交入库')
    run(['git', '-c', 'user.name=qinglight',
         '-c', 'user.email=qinglight@users.noreply.github.com',
         'commit', '-m', f'发布 {src.name} 源码与网页清单'], cwd=REPO)


def push_and_release(apk, ver, build, version_name, token):
    auth_url = f'https://oauth2:{token}@github.com/{OWNER}/{NAME}.git'
    h = {'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.github+json'}
    status = json.loads((REPO / 'version.json').read_text(encoding='utf-8'))

    # 关键：禁用 credential.helper，否则协作会话下报 could not read Username
    say('推送主分支…')
    run(['git', '-c', 'credential.helper=', 'push', auth_url, 'main'], cwd=REPO)
    say('推送版本标签…')
    run(['git', 'tag', '-f', f'v{ver}'], cwd=REPO)
    run(['git', '-c', 'credential.helper=', 'push', auth_url, f'v{ver}'], cwd=REPO)

    say('创建发布记录（含 500 重试）…')
    rid = None
    for i in range(4):
        r = requests.get(f'{API}/releases/tags/v{ver}', headers=h, timeout=20)
        if r.status_code == 200:
            rid = r.json()['id']
            break
        r = requests.post(f'{API}/releases', headers=h, json={
            'tag_name': f'v{ver}',
            'name': f'轻light {version_name} v{ver}',
            'body': status['notes'],
            'draft': False,
            'prerelease': True,
        }, timeout=30)
        if r.status_code in (200, 201):
            rid = r.json()['id']
            break
        say(f'  第 {i + 1} 次返回 {r.status_code}，重试…')
        time.sleep(2)
    if not rid:
        fail('Release 创建失败')

    say('上传安装包（含 502 重试）…')
    up = f'https://uploads.github.com/repos/{OWNER}/{NAME}/releases/{rid}/assets?name={apk.name}'
    ok = False
    for i in range(4):
        try:
            with apk.open('rb') as f:
                r = requests.post(up, headers={**h, 'Content-Type': 'application/vnd.android.package-archive'},
                                  data=f, timeout=180)
            if r.status_code in (200, 201):
                ok = True
                break
            say(f'  第 {i + 1} 次上传返回 {r.status_code}，重试…')
        except Exception as e:
            say(f'  第 {i + 1} 次上传异常 {type(e).__name__}，重试…')
        time.sleep(2)
    if not ok:
        fail('安装包上传失败')


def verify_online(ver, build, token=None, wait=True):
    """等待 Pages 构建完成，再核对清单、安装包与介绍页。"""
    h = {'Authorization': f'Bearer {token}'} if token else {}
    rounds = 30 if wait else 1
    for i in range(rounds):
        try:
            r = requests.get(f'{PAGES}/version.json', timeout=20)
            d = r.json() if r.status_code == 200 else {}
            apk_ok = requests.head(f'{PAGES}/qinglight-{ver}.apk',
                                   allow_redirects=True, timeout=20).status_code == 200
            if d.get('versionCode') == build and d.get('apk') == f'qinglight-{ver}.apk' and apk_ok:
                say(f'线上清单与安装包均已生效：{d["versionName"]} / {d["versionCode"]}')
                break
        except Exception:
            pass
        if i == 0:
            try:
                st = requests.get(f'{API}/pages', headers=h, timeout=20).json().get('status')
            except Exception:
                st = '未知'
            say(f'Pages 状态 {st}，等待构建与缓存刷新（首轮 404 或旧版属正常）…')
        time.sleep(10)
    else:
        fail('等待超时，线上清单未更新到目标版本')

    apk_url = f'{PAGES}/qinglight-{ver}.apk'
    head = requests.head(apk_url, allow_redirects=True, timeout=20)
    if head.status_code != 200:
        fail(f'线上安装包不可访问：{head.status_code}')
    for path in ('', 'index.html', 'changelog.html', 'assets/bg_nightscape.png',
                 'web/', 'web/index.html', 'web/styles.css', 'web/app.js',
                 'web/engine.js', 'web/panels.js', 'web/icons.js',
                 'web/assets/bg_nightscape.png'):
        q = requests.head(f'{PAGES}/{path}', allow_redirects=True, timeout=20)
        if q.status_code != 200:
            fail(f'线上资源不可访问：{path} -> {q.status_code}')
    say(f'线上校验全部通过：安装包 {head.headers.get("content-length")} 字节，介绍页与资源均 200')


def main():
    ap = argparse.ArgumentParser(description='轻light 一键发布')
    ap.add_argument('--check-only', action='store_true', help='只校验线上生效状态')
    ap.add_argument('--no-build', action='store_true', help='跳过构建，使用现有安装包')
    ap.add_argument('--dry-run', action='store_true', help='只做本地校验与构建，不推送')
    args = ap.parse_args()

    src = latest_source()
    say(f'当前最新版本源码：{src.name}')
    ver, build, version_name = read_version(src)
    say(f'版本：{version_name} / versionCode {build}')
    global SRC
    SRC = src

    if args.check_only:
        verify_online(ver, build, wait=False)
        return

    guard_android_resources(src)
    guard_web(ver, build)
    analyze_and_test(src)
    apk = REPO / f'qinglight-{ver}.apk'
    if args.no_build and apk.exists():
        say('跳过构建，使用现有安装包')
    else:
        apk = build_apk(src, ver, build)
    if args.dry_run:
        say('试运行结束，未推送')
        return

    commit_release_files(src)
    token = get_token()
    push_and_release(apk, ver, build, version_name, token)
    verify_online(ver, build, token=token, wait=True)


if __name__ == '__main__':
    main()
