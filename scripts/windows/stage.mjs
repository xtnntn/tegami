import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { Resvg } from '@resvg/resvg-js'

const out = process.argv[2] || '.build/windows'
const read = file => readFileSync(file, 'utf8').replaceAll('\r\n', '\n')
const save = (file, data) => writeFileSync(out + '/' + file, JSON.stringify(data, null, 2))
mkdirSync(out + '/Web', { recursive: true })
save('package.json', { name: 'Tegami', version: JSON.parse(read('package.json')).version, main: 'main.js' })
for (const name of ['main', 'preload', 'desktop', 'updates', 'model', 'mailbox', 'engine', 'composition'])
  copyFileSync('Sources/Windows/' + name + '.js', out + '/' + name + '.js')
for (const name of ['index.html', 'ink.js', 'mail.css', 'mail.js', 'paper.js'])
  copyFileSync('Web/' + name, out + '/Web/' + name)
for (const name of ['OFL.txt', 'Yozai-Regular.woff2'])
  copyFileSync('docs/design/ink/' + name, out + '/Web/' + name)
copyFileSync('scripts/windows/settings.example', out + '/settings.example')

// World.swift is the single source for all model instructions. Accept only
// the literal forms used by Instructions and fail the build on missing text.
const source = read('Sources/Post/World.swift')
const prompts = {}
const literal = /^  static let (\w+) = (?:(\w+) \+ "\\n" \+ )?(?:"""\n([\s\S]*?)\n    """|"([^"\n]+)")$/gm
for (const [, name, prefix, block, line] of source.matchAll(literal)) {
  const value = line ?? block.replace(/^    /gm, '').replace(/\\\((\w+)\)/g, (_, key) => prompts[key])
  prompts[name] = (prefix ? prompts[prefix] + '\n' : '') + value
}
for (const key of ['setting', 'profile', 'choose', 'life', 'eventReview', 'memory', 'firstMotive',
  'firstWrite', 'write', 'reply', 'letterFacts', 'letterReview', 'firstReview']) {
  if (!prompts[key] || /undefined|\\/.test(prompts[key])) throw Error('Check World.swift instruction: ' + key)
}
save('prompts.json', prompts)

// Windows rendering of the envelope and unread seal in scripts/Icon.swift.
for (const unread of [false, true]) {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="256" height="256">
    <defs><linearGradient id="ink" x2="0" y2="1"><stop stop-color="#405459"/><stop offset="1" stop-color="#1f383d"/></linearGradient></defs>
    <rect x="52" y="52" width="920" height="920" rx="204" fill="url(#ink)"/>
    <g transform="translate(512 512) scale(1.13) rotate(-5)">
      <rect x="-294" y="-188" width="588" height="376" rx="24" fill="#fffAed"/>
      <path d="M-294 -172L0 43L294 -172M-294 176L-82 -16M294 176L82 -16" fill="none" stroke="#1f383d" stroke-width="15"/>
      <circle cy="34" r="69" fill="#1f383d"/>
      <path d="M-27 75L26 -6M0 34L-14 9M-8 46L26 42" stroke="#fffAed" stroke-width="8" stroke-linecap="round"/>
      ${unread ? '<circle cx="257" cy="-183" r="108" fill="#ca472e" stroke="#fffAed" stroke-width="16"/>' : ''}
    </g></svg>`
  writeFileSync(out + (unread ? '/unread.png' : '/normal.png'), new Resvg(svg).render().asPng())
}
