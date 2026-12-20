import test from 'node:test';
import assert from 'node:assert/strict';
import {merge,isTranslation} from './sync-github.mjs';
const proof={author:{login:'Alhlhli'},html_url:'https://github.com/Alhlhli/demo/commit/example',
 commit:{message:'Arabic translation',author:{date:'2026-05-01'}},
 files:[{filename:'locales/ar.json',additions:1,patch:'+ "open":"فتح"'}]};
test('Requires evidence from the account, not just an inherited locale',()=>{
 assert.ok(isTranslation(proof));
 assert.ok(!isTranslation({...proof,author:{login:'upstream'}}));
 assert.ok(!isTranslation({...proof,files:[{filename:'README.md',patch:'+ العربية',additions:1}]}));
});
test('Separate projects and translations, exclude other forks, preserve manual entries, avoid duplicates',async()=>{
 const repo={name:'Test',size:12,id:1,created_at:'2026-04-01'};
 const repos=[repo,{...repo,id:2,name:'no',fork:true},{...repo,id:3,name:'ar',fork:true},{...repo,id:4,private:true}];
 const data={programs:[{id:'manual'}],localization:[],islamic:[]};
 const find=async r=>r.id===3?proof:null;
 await merge(repos,data,find);
 const result=structuredClone(data);
 await merge(repos,data,find);
 assert.deepEqual(result,data);
 assert.deepEqual(data.programs.map(i=>i.id),['gh-1','manual']);
 assert.deepEqual(data.localization.map(i=>i.id),['loc-gh-3']);
});
