import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { resolve } from 'node:path'
const root=fileURLToPath(new URL('..',import.meta.url))
const paths={manifest:resolve(root,'config/puzzle-catalogue.json'), model:resolve(root,'PuzzallKit/Sources/PuzzallKit/Model.swift'), swift:resolve(root,'PuzzallKit/Sources/PuzzallKit/PuzzleProductCatalogue.generated.swift'),java:resolve(root,'android/app/src/main/java/com/mohanpednekar/puzzall/PuzzleProductCatalogue.java')}
const targets=['ios','ipados','android','macos','watchos','tvos','visionos','web']
const fields=(value,keys)=>value && typeof value==='object' && !Array.isArray(value) && Object.keys(value).sort().join(',')===keys.sort().join(',')
export function validateCatalogue(manifest,model) {
 if(!fields(manifest,['schemaVersion','product','targetPlatforms','families'])||manifest.schemaVersion!==1||manifest.product!=='puzzall') throw Error('Invalid catalogue identity')
 if(!Array.isArray(manifest.targetPlatforms)||manifest.targetPlatforms.length!==targets.length||new Set(manifest.targetPlatforms).size!==targets.length||targets.some(p=>!manifest.targetPlatforms.includes(p))) throw Error('Platform target set changed; review parity policy')
 // Only the raw enum declaration is inspected. A new kind without product
 // admission, or a catalog entry without a real kind, fails explicitly.
 const declaration=model.match(/public enum PuzzleKind:[^{]+\{([\s\S]*?)\n    public var id:/)?.[1]
 if(!declaration)throw Error('PuzzleKind declaration not found')
 const kinds=[...declaration.matchAll(/^    case ([A-Za-z][A-Za-z0-9]*)\s*$/gm)].map(m=>m[1])
 if(!kinds.length||!Array.isArray(manifest.families)||manifest.families.length!==kinds.length)throw Error('Catalogue and mechanical enum differ')
 const ids=new Set(),released=[],preview=[]
 for(const entry of manifest.families){
   if(!fields(entry,['id','profile'])||typeof entry.id!=='string'||!kinds.includes(entry.id)||ids.has(entry.id))throw Error('Unknown or duplicate puzzle family')
   ids.add(entry.id)
   if(entry.profile==='released')released.push(entry.id)
   else if(entry.profile==='internalPreview')preview.push(entry.id)
   else throw Error('Invalid product profile for puzzle family')
 }
 if(!released.length)throw Error('Empty released catalogue')
 return {released,preview}
}
export function renderCatalogue(manifest,model) {
 const {released,preview}=validateCatalogue(manifest,model)
 const raw=values=>'['+values.map(id=>'.'+id).join(', ')+']'
 return '// Generated from config/puzzle-catalogue.json by tools/generate-puzzle-catalogue.mjs.\n'
  +'// Do not hand-edit. Product selection only; bands come from the engine.\n'
  +'public extension PuzzleKind {\n'
  +'    static let releasedKindsV1: [PuzzleKind] = '+raw(released)+'\n'
  +'    static let internalSoloKindsV1: [PuzzleKind] = releasedKindsV1 + '+raw(preview)+'\n}\n'
}
export function renderAndroidCatalogue(manifest,model) {
 const {released,preview}=validateCatalogue(manifest,model)
 return '// Generated from config/puzzle-catalogue.json; do not hand-edit.\n'
  +'package com.mohanpednekar.puzzall;\n'
  +'final class PuzzleProductCatalogue {\n'
  +'    private static final java.util.Set<String> RELEASED=java.util.Collections.unmodifiableSet(new java.util.HashSet<>(java.util.Arrays.asList('+released.map(id=>JSON.stringify(id)).join(',')+')));\n'
  +'    private static final java.util.Set<String> INTERNAL=java.util.Collections.unmodifiableSet(new java.util.HashSet<>(java.util.Arrays.asList('+[...released,...preview].map(id=>JSON.stringify(id)).join(',')+')));\n'
  +'    static boolean isReleased(String id){return RELEASED.contains(id);}\n'
  +'    static boolean isAdmitted(String id,boolean internalPreview){return (internalPreview?INTERNAL:RELEASED).contains(id);}\n'
  +'    static java.util.Set<String> internalIds(){return INTERNAL;}\n'
  +'    static java.util.Set<String> releasedIds(){return RELEASED;}\n}\n'
}
export function checkCatalogue() {
 const expected=renderCatalogue(JSON.parse(readFileSync(paths.manifest,'utf8')),readFileSync(paths.model,'utf8'))
 if(readFileSync(paths.swift,'utf8')!==expected||readFileSync(paths.java,'utf8')!==renderAndroidCatalogue(JSON.parse(readFileSync(paths.manifest,'utf8')),readFileSync(paths.model,'utf8')))throw Error('Generated puzzle catalogue stale; regenerate from the manifest')
 return expected
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 if(process.argv.includes('--check'))checkCatalogue()
 else { const manifest=JSON.parse(readFileSync(paths.manifest,'utf8')),model=readFileSync(paths.model,'utf8');writeFileSync(paths.swift,renderCatalogue(manifest,model));writeFileSync(paths.java,renderAndroidCatalogue(manifest,model)) }
}
