import {test,expect} from '@playwright/test'
async function open(page){await page.goto('/web/');await expect(page.getByRole('button',{name:'Play',exact:true})).toBeVisible({timeout:90000})}
function solve(cells,n){const answer=[...cells],box=Math.sqrt(n);if(!Number.isInteger(box))throw Error('Unsupported Sudoku shape');function fill(){const i=answer.indexOf(0);if(i===-1)return true;const row=Math.floor(i/n),col=i%n;for(let v=1;v<=n;v++){let ok=true;for(let j=0;j<n;j++){if(answer[row*n+j]===v||answer[j*n+col]===v||answer[(Math.floor(row/box)*box+Math.floor(j/box))*n+Math.floor(col/box)*box+j%box]===v){ok=false;break}}if(!ok)continue;answer[i]=v;if(fill())return true;answer[i]=0}return false}if(!fill())throw Error('No Sudoku solution from visible clues');return answer}
test('actual released catalogue and calibrated Sudoku, accepted actions, reload and completion',async({page})=>{
 const external=[],errors=[];page.on('request',r=>{if(!r.url().startsWith('http://127.0.0.1:4183/'))external.push(r.url())});page.on('pageerror',e=>errors.push(String(e)))
 await open(page);await expect(page.getByLabel('Puzzle',{exact:true}).locator('option')).toHaveCount(23)
 await expect(page.getByLabel('Puzzle',{exact:true}).locator('option[value="slidingTiles"]')).toHaveCount(0)
 await page.getByLabel('Puzzle',{exact:true}).selectOption('sudoku');await expect(page.getByLabel('Difficulty').locator('option')).toHaveText(['Lunar','Solar','Stellar'])
 await page.getByLabel('Difficulty').selectOption('beginner');await page.getByRole('button',{name:'Play',exact:true}).click();await expect(page.getByRole('group',{name:'Sudoku board'})).toBeVisible({timeout:90000})
 const board=page.getByRole('group',{name:'Sudoku board'}),cells=board.getByRole('button'),labels=await cells.evaluateAll(nodes=>nodes.map(x=>x.getAttribute('aria-label'))),givens=labels.map(s=>Number(s.match(/given (\d+)/)?.[1]??0)),n=Math.sqrt(givens.length),answer=solve(givens,n)
 const empty=givens.findIndex(v=>!v);expect(empty).toBeGreaterThanOrEqual(0)
 await cells.nth(empty).click();await page.getByRole('button',{name:'Enter '+answer[empty],exact:true}).click();await expect(cells.nth(empty)).toHaveAccessibleName(new RegExp(', '+answer[empty]+'$'))
 await page.reload();await expect(board).toBeVisible({timeout:90000});await expect(cells.nth(empty)).toHaveAccessibleName(new RegExp(', '+answer[empty]+'$'))
 await page.getByRole('button',{name:'Undo',exact:true}).click();await expect(cells.nth(empty)).toHaveAccessibleName(/empty$/)
 for(let i=0;i<givens.length;i++)if(!givens[i]){await cells.nth(i).click();await page.getByRole('button',{name:'Enter '+answer[i],exact:true}).click()}
 await expect(page.getByRole('status')).toHaveText('Puzzle solved!');await expect(page.getByLabel('Puzzles solved')).toHaveText('1 solved')
 await page.reload();await expect(page.getByLabel('Puzzles solved')).toHaveText('1 solved');await expect(board).toHaveAttribute('data-completed','true')
 await page.getByRole('button',{name:'Choose puzzle'}).click();await expect(page.getByRole('button',{name:'Play',exact:true})).toBeVisible()
 await expect(page.getByRole('button',{name:/purchase|sign in|league|watch ad/i})).toHaveCount(0)
 expect(external).toEqual([]);expect(errors).toEqual([])
})
test('foreign/corrupt save fails closed without deleting existing bytes',async({page})=>{
 await page.addInitScript(()=>localStorage.setItem('puzzall.web.solo.v1','{"format":"unrelated"}'))
 await page.goto('/web/');await expect(page.getByRole('status')).toContainText('Invalid local save', {timeout:90000})
 expect(await page.evaluate(()=>localStorage.getItem('puzzall.web.solo.v1'))).toBe('{"format":"unrelated"}')
})
test('compact 320px controls and genuine Maze tap direction and restore',async({page})=>{
 await page.setViewportSize({width:320,height:568});await open(page)
 await page.getByLabel('Puzzle',{exact:true}).selectOption('maze');await page.getByRole('button',{name:'Play',exact:true}).click();const board=page.getByRole('group',{name:'Maze board'});await expect(board).toBeVisible({timeout:90000})
 await board.getByRole('button').first().click();const draw=page.getByRole('button',{name:/^Draw /}).first();await expect(draw).toBeVisible();await draw.click()
 await expect(board.getByRole('button',{name:/, drawn /}).first()).toBeVisible();await page.reload();await expect(board.getByRole('button',{name:/, drawn /}).first()).toBeVisible({timeout:90000})
 expect(await page.evaluate(()=>document.documentElement.scrollWidth)).toBeLessThanOrEqual(320)
})
