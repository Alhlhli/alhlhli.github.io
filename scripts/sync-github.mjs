import fs from 'node:fs';
import {pathToFileURL} from 'node:url';

const owner = 'Alhlhli';
const headers = {Accept:'application/vnd.github+json'};
if (process.env.GITHUB_TOKEN) headers.Authorization = 'Bearer ' + process.env.GITHUB_TOKEN;

async function get(path) {
  const response = await fetch('https://api.github.com' + path, {
    headers, signal:AbortSignal.timeout(30000)
  });
  if (!response.ok) throw Error(path + ' returned ' + response.status);
  return response.json();
}
async function* pages(path) {
  for (let page=1; ; page++) {
    const rows = await get(path + '&per_page=100&page=' + page);
    if (!Array.isArray(rows)) throw Error('Invalid GitHub response');
    yield* rows;
    if (rows.length < 100) return;
  }
}
export function isTranslation(commit) {
  if (commit.author?.login?.toLowerCase() !== owner.toLowerCase()) return false;
  const explicit = /تعريب|ترجمة.*عربي|arabic|\bar[-_]sa\b/i.test(commit.commit.message);
  return commit.files?.some(file => {
    if (!file.additions || file.status==='removed') return false;
    const locale = /(?:^|[./_-])(?:ar(?:[-_]sa)?|arabic)(?:[./_-]|$)/i.test(file.filename);
    const resource = /locales?|translations?|i18n|lang(uages?)?|\.resx$|\.po$|\.ts$|\.json$/i.test(file.filename);
    const arabic = /^\+[^+\n]*[ء-ي]/m.test(file.patch || '');
    return (locale || (explicit && resource)) && (arabic || (explicit && locale && file.additions>2));
  }) || false;
}
async function evidence(repo) {
  if (!repo.size) return null;
  const base = '/repos/' + owner + '/' + encodeURIComponent(repo.name) + '/commits';
  for await (const summary of pages(base+'?author='+owner)) {
    const change = await get(base+'/'+summary.sha);
    if (isTranslation(change)) return change;
  }
  return null;
}
export async function merge(repos, data, find=evidence) {
  const known = [...data.programs,...data.islamic,...data.localization];
  const incoming = {programs:[], localization:[]};
  for (const repo of repos) {
    const name=repo.name;
    if (repo.private || repo.disabled || !repo.size || !/^[\w.-]+$/.test(name) ||
        ['alhlhli','.github','alhlhli.github.io'].includes(name.toLowerCase())) continue;
    const url='https://github.com/'+owner+'/'+name;
    const prev=known.find(i=>i.repoId===repo.id || i.githubUrl?.toLowerCase()===url.toLowerCase());
    if (prev && !prev.autoSync) continue;
    const base={githubUrl:url,repoId:repo.id,autoSync:true,source:'github'};
    if (repo.fork) {
      const proof=prev?.contributionUrl ? {html_url:prev.contributionUrl,commit:{author:{date:prev.updatedAt}}} : await find(repo);
      if (!proof) continue;
      const date=proof.commit.author.date.slice(0,10);
      const title='تعريب '+name;
      const summary='مساهمة في ترجمة واجهة '+name+' إلى العربية. راجع التغييرات في سجل المساهمة.';
      incoming.localization.push({...base,id:'loc-gh-'+repo.id,title,name:title,originalName:name,
        version:date,updatedAt:date,contributionUrl:proof.html_url,summary,description:summary,
        category:'تعريب البرامج',badge:'مساهمة تعريب',tags:[name,'GitHub','تعريب'],
        english:{title:name+' — Arabic translation',description:'Arabic interface translation for '+name+'. See the linked commit for the changes.'}});
    } else {
      const tech=repo.language || 'GitHub';
      const summary='مشروع '+name+' على GitHub'+(repo.language?' بلغة '+tech:'')+'، مع ملفات المصدر وسجل التحديثات.';
      const english=name+' on GitHub'+(repo.language?' · '+tech:'')+'. Browse source files and revision history.';
      const description=repo.description?.trim().slice(0,320) || '';
      // Authors may supply both languages separated by a spaced vertical bar.
      const parts=description.split(/\s+\|\s+/);
      const ar=parts.find(part=>/[ء-ي]/.test(part));
      const en=parts.find(part=>/[a-z]/i.test(part) && !/[ء-ي]/.test(part));
      incoming.programs.push({...base,id:'gh-'+repo.id,title:name,name,tech,programType:'created',
        typeLabel:'تطوير عامر الحلحلي',category:'مشاريع GitHub',badge:'GitHub',
        updatedAt:repo.created_at.slice(0,10),summary:ar||summary,description:ar||summary,
        tags:[name,...new Set([tech,'GitHub',...(repo.topics||[]).slice(0,3)])],
        english:{title:name,description:en||english}});
    }
  }
  for (const key of Object.keys(incoming)) {
    incoming[key].sort((a,b)=>b.updatedAt.localeCompare(a.updatedAt)||b.repoId-a.repoId);
    data[key]=[...incoming[key],...data[key].filter(i=>!i.autoSync)];
  }
  return data;
}
async function run() {
  const repos=[];
  for await (const repo of pages('/users/'+owner+'/repos?type=owner&sort=created')) repos.push(repo);
  if (!repos.some(r=>r.name.toLowerCase()==='alhlhli.github.io')) throw Error('Incomplete repository list');
  const data={};
  for(const type of ['programs','localization','islamic']) data[type]=JSON.parse(fs.readFileSync('data/'+type+'.json'));
  await merge(repos,data);
  for(const type of ['programs','localization']){
    fs.writeFileSync('data/'+type+'.json',JSON.stringify(data[type],null,2)+'\n');
    console.log(type,data[type].length);
  }
  console.log('Public repositories checked:',repos.length);
}
if (import.meta.url===pathToFileURL(process.argv[1]).href) await run();
