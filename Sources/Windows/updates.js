'use strict'
const releases = 'https://github.com/xtnntn/tegami/releases'
const version = /^(0|[1-9]\d{0,8})(\.(0|[1-9]\d{0,8})){2}$/

async function checkUpdate(current, fetch = globalThis.fetch) {
  const head = url => fetch(url, {
    method: 'HEAD', credentials: 'omit', cache: 'no-store', signal: AbortSignal.timeout(12000)
  })
  const response = await head(releases + '/latest')
  const latest = response.url.slice((releases + '/tag/v').length)
  if (response.status !== 200 || response.url !== releases + '/tag/v' + latest ||
      !version.test(current) || !version.test(latest)) throw Error('Invalid release')
  const result = { current, latest }
  const order = current.localeCompare(latest, 'en', { numeric: true })
  if (order >= 0) return { ...result, status: order ? 'ahead' : 'current' }

  const download = releases + '/download/v' + latest + '/Tegami-' + latest + '-Windows-x64-Setup.exe'
  const asset = await head(download)
  if (asset.status === 404) return { ...result, status: 'pending' }
  if (asset.status !== 200 || new URL(asset.url).origin !== 'https://release-assets.githubusercontent.com')
    throw Error('Invalid installer')
  return { ...result, status: 'available', download }
}
module.exports = { checkUpdate }
