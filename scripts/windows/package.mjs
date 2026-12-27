import { cpSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync, renameSync, rmSync } from 'node:fs'
import { basename, dirname, join, resolve } from 'node:path'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import electron from 'electron'
import { Data, NtExecutable, NtExecutableResource, Resource } from 'resedit'
import { Resvg } from '@resvg/resvg-js'
import { installer } from './installer.mjs'

if (process.platform !== 'win32' || process.arch !== 'x64') throw Error('Build on Windows x64')
mkdirSync('.build', { recursive: true })
const temp = mkdtempSync(resolve('.build/portable-'))
const dir = join(temp, 'Tegami')
const runtime = dirname(electron)
cpSync(runtime, dir, { recursive: true, filter: src =>
  !['electron.exe', 'default_app.asar'].some(name => src.endsWith(name)) })
// Stage into a fresh directory so an old development build cannot leak into a ZIP.
const stage = join(dir, 'resources/app')
execFileSync(process.execPath, ['scripts/windows/stage.mjs', stage])
const { version } = JSON.parse(readFileSync(join(stage, 'package.json')))

const exe = NtExecutable.from(readFileSync(electron), { ignoreCert: true })
const resources = NtExecutableResource.from(exe)
const png = readFileSync(stage + '/normal.png').toString('base64')
const icons = [16, 24, 32, 48, 64, 128, 256].map(size => {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${size}" height="${size}"><image width="100%" height="100%" xlink:href="data:image/png;base64,${png}"/></svg>`
  return Data.RawIconItem.from(new Resvg(svg).render().asPng(), size, size, 32)
})
const [group] = Resource.IconGroupEntry.fromEntries(resources.entries)
Resource.IconGroupEntry.replaceIconsForResource(resources.entries, group.id, group.lang, icons)
for (const info of Resource.VersionInfo.fromEntries(resources.entries)) {
  for (const lang of info.getAllLanguagesForStringValues()) {
    info.setStringValues(lang, { ProductName: 'Tegami', CompanyName: 'Tegami', FileDescription: 'Tegami',
      InternalName: 'Tegami', OriginalFilename: 'Tegami.exe' })
  }
  info.setFileVersion(version)
  info.setProductVersion(version)
  info.outputToResourceEntries(resources.entries)
}
resources.outputResource(exe)
writeFileSync(join(dir, 'Tegami.exe'), Buffer.from(exe.generate()))
mkdirSync('dist', { recursive: true })
const zip = `Tegami-${version}-Windows-x64.zip`
execFileSync('tar.exe', ['-a', '-cf', join(temp, zip), '-C', temp, 'Tegami'])
const packages = [zip]
if (process.argv.includes('--installer')) packages.push(await installer(temp, version, icons))
for (const name of packages) {
  renameSync(join(temp, name), join('dist', name))
  const hash = createHash('sha256').update(readFileSync(join('dist', name))).digest('hex')
  writeFileSync(join('dist', name + '.sha256'), hash + '  ' + name + '\n')
  console.log('dist/' + name, hash)
}
if (dirname(temp) === resolve('.build') && basename(temp).startsWith('portable-'))
  rmSync(temp, { recursive: true })
