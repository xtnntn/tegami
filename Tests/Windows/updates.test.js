'use strict'
const test = require('node:test')
const assert = require('node:assert/strict')
const { checkUpdate } = require('../../.build/windows/updates')
const base = 'https://github.com/xtnntn/tegami/releases'
const installer = base + '/download/v0.4.10/Tegami-0.4.10-Windows-x64-Setup.exe'

function check(current, tag = 'v0.4.10', status = 200) {
  return checkUpdate(current, async (url, options) => {
    assert.equal(options.method, 'HEAD')
    assert.equal(options.credentials, 'omit')
    if (url === base + '/latest') return { status: 200, url: base + '/tag/' + tag }
    assert.equal(url, installer)
    return { status, url: 'https://release-assets.githubusercontent.com/file' }
  })
}

test('Windows updates use numeric versions and only offer an uploaded x64 installer', async () => {
  assert.equal((await check('0.4.9')).download, installer)
  for (const [version, code, status] of [['0.5.0', 200, 'ahead'], ['0.4.10', 200, 'current'], ['0.4.9', 404, 'pending']]) {
    const result = await check(version, 'v0.4.10', code)
    assert.equal(result.status, status)
    assert.equal(result.download, undefined)
  }
  await assert.rejects(check('0.4.9', 'v0.4.10', 403))
  for (const tag of ['v0.4.11-rc1', 'v0.4', 'v01.0.0', 'v1.2.3?next=other', 'v1.2.3/other'])
    await assert.rejects(check('0.4.9', tag), /Invalid release/)
  await assert.rejects(checkUpdate('0.4.9', async () => ({ status: 200, url: 'https://example.com/tag/v1.0.0' })))
})
