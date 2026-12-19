from pathlib import Path
import re
from lupa.lua51 import LuaRuntime
lua=LuaRuntime();checked=0
for p in Path('.').glob('*.lua'):
 for token in re.findall(r'"(?:[^"\\]|\\.)*"',p.read_text(encoding='utf-8-sig')):
  if token.startswith(('"Interface','"Fonts')):
   value=lua.eval(token)
   assert "\\" in value,f'{p.name}: invalid runtime asset path {value!r}'
   assert not any(ord(c)<32 for c in value),f'{p.name}: escaped control character in asset path {value!r}'
   checked+=1
print(f'PASS: {checked} runtime font/texture path values preserve their directory separators.')
