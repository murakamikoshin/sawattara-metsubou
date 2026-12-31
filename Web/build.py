"""画面を1つのフォルダ(Web/dist)にまとめる。通信なしで動くように、three.jsもフォントも中に入れる。
使い方: cd Web && npm ci && python3 build.py"""
import glob, os, re, shutil, subprocess
os.chdir(os.path.dirname(os.path.abspath(__file__)))
subprocess.run(['node_modules/.bin/esbuild', 'src/app.js', '--bundle', '--minify', '--format=iife', '--target=safari17', '--outfile=dist/app.js', '--legal-comments=eof'], check=True)
html = open('src/index.html').read()
open('dist/index.html', 'w').write(html.replace('<!--mock-->\n', ''))
open('test/index.html', 'w').write(html.replace('<head>', '<head><base href="../dist/">').replace('<!--mock-->', '<script src="../src/mock.js"></script>'))
# 使う文字を含むフォントの断片だけを入れる
used = {ord(c) for f in glob.glob('src/*') for c in open(f).read()} | set(range(0x20, 0x7f)) | {ord(c) for c in '年月日時分秒人位'}
shutil.rmtree('dist/fonts', ignore_errors=True); os.makedirs('dist/fonts')
css = []
for pkg, weights in (('shippori-mincho-b1', [800]), ('zen-kaku-gothic-new', [500, 700, 900])):
    base = f'node_modules/@fontsource/{pkg}/'
    for w in weights:
        for face in re.findall(r'@font-face\s*{.*?}', open(f'{base}{w}.css').read(), re.S):
            rng = re.search(r'unicode-range:\s*([^;}]+)', face)
            if rng:
                hit = False
                for part in rng[1].split(','):
                    a, _, b = part.strip()[2:].partition('-')
                    lo, hi = int(a, 16), int(b or a, 16)
                    if any(lo <= u <= hi for u in used): hit = True
                if not hit: continue
            f = re.search(r'files/([^)"\']+\.woff2)', face)[1]
            shutil.copy(f'{base}files/{f}', 'dist/fonts/' + f)
            face = re.sub(r'src:[^;]+;', f"src:url(fonts/{f}) format('woff2');", face).replace('swap', 'block')
            css.append(re.sub(r'\s+', ' ', face))
    shutil.copy(base + 'LICENSE', f'dist/fonts/{pkg}-LICENSE.txt')
open('dist/fonts.css', 'w').write('\n'.join(css))
size = sum(os.path.getsize(p) for p in glob.glob('dist/**', recursive=True) if os.path.isfile(p))
print(f'dist {size/1e6:.1f}MB フォント{len(css)}個')
