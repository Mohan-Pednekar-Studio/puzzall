import {test,expect} from '@playwright/test'
const noticeCopy='This web version is for exploration and testing only. It may be discontinued after the official App Store and Google Play launch.'
async function dismissNotice(page){const notice=page.getByRole('dialog',{name:'About this web version'});await expect(notice).toBeVisible({timeout:90000});await expect(notice.getByText(noticeCopy,{exact:true})).toBeVisible();await expect(notice.getByText('Your progress may not transfer to the official apps.',{exact:true})).toBeVisible();await expect(page.getByRole('button',{name:'Play',exact:true})).toHaveCount(0);await notice.getByRole('button',{name:'Continue',exact:true}).click();await expect(notice).toBeHidden()}
async function open(page,url='/play/'){await page.goto(url);await dismissNotice(page);await expect(page.getByRole('button',{name:'Play',exact:true})).toBeVisible({timeout:90000})}
function solve(cells,n){const answer=[...cells],box=Math.sqrt(n);if(!Number.isInteger(box))throw Error('Unsupported Sudoku shape');function fill(){const i=answer.indexOf(0);if(i===-1)return true;const row=Math.floor(i/n),col=i%n;for(let v=1;v<=n;v++){let ok=true;for(let j=0;j<n;j++){if(answer[row*n+j]===v||answer[j*n+col]===v||answer[(Math.floor(row/box)*box+Math.floor(j/box))*n+Math.floor(col/box)*box+j%box]===v){ok=false;break}}if(!ok)continue;answer[i]=v;if(fill())return true;answer[i]=0}return false}if(!fill())throw Error('No Sudoku solution from visible clues');return answer}
test('actual released catalogue and calibrated Sudoku, accepted actions, reload and completion',async({page})=>{
 const external=[],errors=[];page.on('request',r=>{if(!r.url().startsWith('http://127.0.0.1:4183/'))external.push(r.url())});page.on('pageerror',e=>errors.push(String(e)))
 await page.goto('/');expect(new URL(page.url()).pathname).toBe('/');await expect(page.getByRole('heading',{name:'Puzzall: Logic Puzzles'})).toBeVisible();await expect(page.getByRole('dialog')).toHaveCount(0);await page.getByRole('link',{name:'Play on the web'}).click();await dismissNotice(page);await expect(page.getByRole('button',{name:'Play',exact:true})).toBeVisible({timeout:90000});expect(new URL(page.url()).pathname).toBe('/play/');await expect(page.getByLabel('Puzzle',{exact:true}).locator('option')).toHaveCount(23)
 await expect(page.getByLabel('Puzzle',{exact:true}).locator('option[value="slidingTiles"]')).toHaveCount(0)
 await page.getByLabel('Puzzle',{exact:true}).selectOption('sudoku');await expect(page.getByLabel('Difficulty').locator('option')).toHaveText(['Lunar','Solar','Stellar'])
 await page.getByLabel('Difficulty').selectOption('beginner');await page.getByRole('button',{name:'Play',exact:true}).click();await expect(page.getByRole('group',{name:'Sudoku board'})).toBeVisible({timeout:90000})
 const board=page.getByRole('group',{name:'Sudoku board'}),cells=board.getByRole('button'),labels=await cells.evaluateAll(nodes=>nodes.map(x=>x.getAttribute('aria-label'))),givens=labels.map(s=>Number(s.match(/given (\d+)/)?.[1]??0)),n=Math.sqrt(givens.length),answer=solve(givens,n)
 const empty=givens.findIndex(v=>!v);expect(empty).toBeGreaterThanOrEqual(0)
 await cells.nth(empty).click();await page.getByRole('button',{name:'Enter '+answer[empty],exact:true}).click();await expect(cells.nth(empty)).toHaveAccessibleName(new RegExp(', '+answer[empty]+'$'))
 await page.goto('/web/');await page.getByRole('link',{name:'Play on the web'}).click();await dismissNotice(page);await expect(board).toBeVisible({timeout:90000});await expect(cells.nth(empty)).toHaveAccessibleName(new RegExp(', '+answer[empty]+'$'))
 await page.reload();await dismissNotice(page);await expect(board).toBeVisible({timeout:90000});await expect(cells.nth(empty)).toHaveAccessibleName(new RegExp(', '+answer[empty]+'$'));await page.getByRole('button',{name:'Undo',exact:true}).click();await expect(cells.nth(empty)).toHaveAccessibleName(/empty$/)
 for(let i=0;i<givens.length;i++)if(!givens[i]){await cells.nth(i).click();await page.getByRole('button',{name:'Enter '+answer[i],exact:true}).click()}
 await expect(page.getByRole('status',{name:'Game status'})).toHaveText('Puzzle solved!');await expect(page.getByLabel('Puzzles solved')).toHaveText('1 solved')
 await page.reload();await dismissNotice(page);await expect(page.getByLabel('Puzzles solved')).toHaveText('1 solved');await expect(board).toHaveAttribute('data-completed','true')
 await page.getByRole('button',{name:'Choose puzzle'}).click();await expect(page.getByRole('button',{name:'Play',exact:true})).toBeVisible();await expect(page.getByRole('dialog',{name:'About this web version'})).toBeHidden();await page.getByRole('button',{name:'Return to puzzle'}).click();await expect(board).toBeVisible();await expect(page.getByRole('dialog',{name:'About this web version'})).toBeHidden()
 await expect(page.getByRole('button',{name:/purchase|sign in|league|watch ad/i})).toHaveCount(0)
 expect(external).toEqual([]);expect(errors).toEqual([])
})
test('visible family search filters without replacing or starting a puzzle',async({page})=>{
 await page.setViewportSize({width:320,height:568});await open(page)
 const search=page.getByRole('searchbox',{name:'Search puzzles'}),kind=page.getByLabel('Puzzle',{exact:true})
 await kind.selectOption('sudoku');await page.getByLabel('Difficulty').selectOption('medium')
 const before=await page.evaluate(()=>localStorage.getItem('puzzall.web.solo.v1'))
 await search.fill('SÚDOKU');await expect(page.locator('#searchChoices button')).toHaveText(['Sudoku','Jigsaw Sudoku'])
 await expect(page.getByRole('button',{name:'Play',exact:true})).toBeHidden()
 await search.fill('sliding tiles');await expect(page.locator('#searchStatus')).toContainText('No matching puzzles')
 await expect(page.locator('#searchChoices button')).toHaveCount(0)
 await page.getByRole('button',{name:'Clear search'}).click()
 await expect(kind).toHaveValue('sudoku');await expect(page.getByLabel('Difficulty')).toHaveValue('medium')
 await search.fill('MAZE');await expect(page.locator('#searchChoices button')).toHaveText(['Maze'])
 await page.getByRole('button',{name:'Maze',exact:true}).click()
 await expect(kind).toHaveValue('maze');await expect(page.getByRole('button',{name:'Play',exact:true})).toBeVisible()
 expect(await page.evaluate(()=>localStorage.getItem('puzzall.web.solo.v1'))).toBe(before)
 await page.getByRole('button',{name:'Play',exact:true}).click()
 const board=page.getByRole('group',{name:'Maze board'});await expect(board).toBeVisible({timeout:90000})
 const existing=await page.evaluate(()=>localStorage.getItem('puzzall.web.solo.v1'))
 await page.getByRole('button',{name:'Choose puzzle'}).click()
 await search.fill('binary puzzle');await expect(page.locator('#searchChoices button')).toHaveText(['Binary Puzzle'])
 await page.getByRole('button',{name:'Binary Puzzle',exact:true}).click()
 await page.getByRole('button',{name:'Return to puzzle'}).click()
 await expect(board).toBeVisible()
 expect(await page.evaluate(()=>localStorage.getItem('puzzall.web.solo.v1'))).toBe(existing)
 expect(await page.evaluate(()=>document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
})
test('foreign/corrupt save fails closed without deleting existing bytes',async({page})=>{
 await page.addInitScript(()=>localStorage.setItem('puzzall.web.solo.v1','{"format":"unrelated"}'))
 await page.goto('/play/');await dismissNotice(page);await expect(page.getByRole('status',{name:'Game status'})).toContainText('Invalid local save', {timeout:90000})
 expect(await page.evaluate(()=>localStorage.getItem('puzzall.web.solo.v1'))).toBe('{"format":"unrelated"}')
})
test('compact 320px controls and genuine Maze tap direction and restore',async({page})=>{
 await page.setViewportSize({width:320,height:568});await open(page)
 await page.getByLabel('Puzzle',{exact:true}).selectOption('maze');await page.getByRole('button',{name:'Play',exact:true}).click();const board=page.getByRole('group',{name:'Maze board'});await expect(board).toBeVisible({timeout:90000})
 await board.getByRole('button').first().click();const draw=page.getByRole('button',{name:/^Draw /}).first();await expect(draw).toBeVisible();await draw.click()
 await expect(board.getByRole('button',{name:/, drawn /}).first()).toBeVisible();const remove=page.getByRole('button',{name:/^Remove /}).first();await expect(remove).toBeVisible();const dir=(await remove.textContent()).replace('Remove ','');const arrow={north:'ArrowUp',east:'ArrowRight',south:'ArrowDown',west:'ArrowLeft'}[dir];await page.keyboard.press('Alt+'+arrow);await expect(board.getByRole('button',{name:/, drawn /})).toHaveCount(0);await page.keyboard.press('Shift+'+{ArrowUp:'ArrowDown',ArrowRight:'ArrowLeft',ArrowDown:'ArrowUp',ArrowLeft:'ArrowRight'}[arrow]);await expect(board.getByRole('button',{name:/, drawn /}).first()).toBeVisible();await page.reload();await dismissNotice(page);await expect(board.getByRole('button',{name:/, drawn /}).first()).toBeVisible({timeout:90000})
 expect(await page.evaluate(()=>document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
})

test('Japanese language-only locale uses the generic number-puzzle name',async({browser})=>{
 const context=await browser.newContext({locale:'ja'});try{const p=await context.newPage();await open(p,'http://127.0.0.1:4183/play/');await expect(p.getByLabel('Puzzle',{exact:true}).locator('option[value="sudoku"]')).toHaveText('Number Place')}finally{await context.close()}
})

for(const width of [320,1024])test('landing remains separate and accessible at '+width+'px',async({page})=>{
 await page.setViewportSize({width,height:800});const response=await page.goto('/');expect(response.status()).toBe(200);expect(new URL(page.url()).pathname).toBe('/');await expect(page.getByRole('heading',{name:'Puzzall: Logic Puzzles'})).toBeVisible();const link=page.getByRole('link',{name:'Play on the web'});await expect(link).toBeVisible();await expect(link).toHaveAttribute('href','/play/');expect(await page.evaluate(()=>document.documentElement.scrollWidth)).toBeLessThanOrEqual(width);await expect(page.locator('script,link[rel=manifest]')).toHaveCount(0);expect(await page.evaluate(()=>navigator.serviceWorker.controller)).toBeNull();await page.reload();expect(new URL(page.url()).pathname).toBe('/');await expect(link).toBeVisible();
})
test('slash-free play URL resolves to canonical game and notice',async({page})=>{await open(page,'/play');expect(new URL(page.url()).pathname).toBe('/play/')})
for(const alias of ['/web','/web/','/web/index.html'])test('web informational '+alias+' stays separate until explicit play',async({page})=>{await page.goto(alias);expect(['/web/','/web/index.html']).toContain(new URL(page.url()).pathname);await expect(page.getByRole('heading',{name:'Web and PWA'})).toBeVisible();await expect(page.getByRole('dialog')).toHaveCount(0);await expect(page.locator('script,link[rel=manifest]')).toHaveCount(0);await page.getByRole('link',{name:'Play on the web'}).click();expect(new URL(page.url()).pathname).toBe('/play/');await dismissNotice(page)})

for(const [path,title] of [['ios','Puzzall for iPhone and iPad'],['android','Puzzall for Android'],['watch','Puzzall for Apple Watch']])test(path+' describes truthful platform status',async({page})=>{
 await page.goto('/'+path);expect(new URL(page.url()).pathname).toBe('/'+path+'/');await expect(page.getByRole('heading',{name:title})).toBeVisible();await expect(page.getByRole('link',{name:'Play on the web'})).toHaveAttribute('href','/play/');await expect(page.locator('script,link[rel=manifest]')).toHaveCount(0);await expect(page.getByRole('link',{name:'Puzzall home'})).toHaveAttribute('href','/')
})

test('one interrupted engine download recovers without asking the player',async({page})=>{
 let attempts=0
 await page.route('**/play/engine/payload-000.bin',route=>++attempts===1?route.abort('failed'):route.continue())
 await open(page);expect(attempts).toBe(2)
})
test('a persistent network failure shows a visible Retry that recovers without touching the save',async({page})=>{
 await open(page);await page.getByRole('button',{name:'Play',exact:true}).click();await expect(page.getByRole('group',{name:/ board$/})).toBeVisible({timeout:30000})
 const save=await page.evaluate(()=>localStorage.getItem('puzzall.web.solo.v1'));expect(save).toBeTruthy()
 let recover=false,attempts=0
 await page.route('**/play/engine/payload-000.bin',route=>{if(recover)return route.continue();attempts++;return route.abort('failed')})
 await page.reload();await dismissNotice(page)
 const status=page.getByRole('status',{name:'Game status'}),retry=page.getByRole('button',{name:'Retry',exact:true})
 await expect(status).toContainText('Check your connection',{timeout:60000});await expect(retry).toBeEnabled();expect(attempts).toBe(3)
 await expect(page.getByRole('button',{name:'Play',exact:true})).toBeHidden();await expect(page.getByRole('group',{name:/ board$/})).toBeHidden()
 expect(await page.evaluate(()=>localStorage.getItem('puzzall.web.solo.v1'))).toBe(save)
 recover=true;await retry.click();await dismissNotice(page)
 await expect(page.getByRole('group',{name:/ board$/})).toBeVisible({timeout:90000});await expect(retry).toBeHidden()
 expect(JSON.parse(await page.evaluate(()=>localStorage.getItem('puzzall.web.solo.v1')))).toEqual(JSON.parse(save))
})
test('corrupted engine bytes fail closed as an incomplete version without automatic retries',async({page})=>{
 let attempts=0
 await page.route('**/play/engine/payload-000.bin',async route=>{attempts++;const response=await route.fetch(),body=await response.body();body[0]^=1;await route.fulfill({response,body})})
 await page.goto('/play/');await dismissNotice(page)
 await expect(page.getByRole('status',{name:'Game status'})).toContainText('This preview version is incomplete',{timeout:60000})
 await expect(page.getByRole('button',{name:'Retry',exact:true})).toBeEnabled();await expect(page.getByRole('button',{name:'Play',exact:true})).toBeHidden()
 expect(attempts).toBe(1)
})
