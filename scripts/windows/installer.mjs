import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { Data } from 'resedit'
import { Resvg } from '@resvg/resvg-js'

// The Chinese translation isn't bundled with all Inno Setup 6 distributions.
async function translation() {
  const cache = '.build/ChineseSimplified.isl'
  const url = 'https://raw.githubusercontent.com/jrsoftware/issrc/is-6_7_1/Files/Languages/Unofficial/ChineseSimplified.isl'
  let data
  if (existsSync(cache)) data = readFileSync(cache)
  else {
    const response = await fetch(url, { signal: AbortSignal.timeout(30000) })
    if (!response.ok) throw Error('Cannot download Inno Setup translation: ' + response.status)
    data = Buffer.from(await response.arrayBuffer())
  }
  if (createHash('sha256').update(data).digest('hex') !==
      '7d544b9bb1d142cfa11f2e5d3cc8abe2e55f8e066c5124e3772675aa236e1278')
    throw Error('Unexpected Inno Setup translation checksum')
  return '\ufeff' + data.toString('utf8')
}

export async function installer(work, version, icons) {
  const compiler = process.env.ISCC || join(process.env['ProgramFiles(x86)'], 'Inno Setup 6', 'ISCC.exe')
  if (!existsSync(compiler)) throw Error('Install Inno Setup 6 or set ISCC to the compiler path')
  writeFileSync(join(work, 'ChineseSimplified.isl'), await translation())
  const ico = new Data.IconFile()
  ico.icons = icons.map(data => ({ data }))
  writeFileSync(join(work, 'Tegami.ico'), Buffer.from(ico.generate()))

  // Frame the postbox from the Mac installer in the tall Windows wizard panel.
  const coast = readFileSync('scripts/dmg/coast.png').toString('base64')
  const art = `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"
      width="492" height="942" viewBox="0 0 492 942">
    <image width="1413" height="942" xlink:href="data:image/png;base64,${coast}"/>
    <g transform="translate(246 268) rotate(-9)" stroke="#244548" stroke-width="5" stroke-linejoin="round">
      <rect x="-114" y="-71" width="228" height="142" rx="6" fill="#fffcf4"/>
      <path d="M-112 68L-29 -1M112 68L29 -1M-112 -66L0 18L112 -66" fill="none"/>
      <circle cy="16" r="18" fill="#b94429" stroke="#fff8ea" stroke-width="3"/>
    </g>
    <path d="M144 698C147 478 397 562 366 423C360 393 317 375 282 366"
      fill="none" stroke="#597571" stroke-width="3" stroke-dasharray="8 11"/>
  </svg>`
  writeFileSync(join(work, 'postcard.png'), new Resvg(art).render().asPng())
  execFileSync(compiler, ['/Qp', '/DWork=' + work, '/DVersion=' + version,
    resolve('scripts/windows/tegami.iss')], { stdio: 'inherit' })
  return `Tegami-${version}-Windows-x64-Setup.exe`
}
