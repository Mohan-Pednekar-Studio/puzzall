// New identity must be verified in App Store Connect before release admission.
// No historical record can be used as a substitute or mutated by this check.
import {readFileSync} from 'node:fs'
const config=JSON.parse(readFileSync(new URL('./app-identity.json',import.meta.url),'utf8'))
export const APP_ID=config.appStoreConnectId ?? ''
export const BUNDLE=config.bundleId
export const priorAppIds=Object.freeze([...config.historicalAppStoreConnectIds])
export function requireFreshAppId(id=APP_ID){
  if(typeof id!=='string'||!/^\d+$/.test(id)||priorAppIds.includes(id)||id==="6841083265")throw Error('Fresh Apple app ID not verified')
  return id
}
