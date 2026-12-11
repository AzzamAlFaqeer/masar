import { createClient } from '@supabase/supabase-js';
const U='https://wdvwhtidcwanttvasaav.supabase.co', K='sb_publishable_SnI8DimvIwiCoW918IP1DA_oH8gSLNF';
const mk=()=>createClient(U,K,{auth:{persistSession:false,autoRefreshToken:false}});
async function login(n,code='123456'){const c=mk();const p=`+96650000000${n}`;await c.auth.signInWithOtp({phone:p});const{data,error}=await c.auth.verifyOtp({phone:p,token:code,type:'sms'});if(error)throw new Error(n+': '+error.message);return c;}
const ORGA='10a58bb2-2c28-422c-b1d2-22884cd695e6', ORGB='0622c834-c0fd-4f09-8814-586e9aa517aa';
let pass=0, fail=0;
const ck=(n,ok,d='')=>{ok?pass++:fail++;console.log(`${ok?'PASS':'FAIL'}  ${n}${d?'  -> '+d:''}`);};

const PCODE=process.env.PLATFORM_CODE; // platform-admin OTP is vault-only; pass it to include platform checks
const platform=PCODE?await login(8,PCODE):null, adminA=await login(3), adminB=await login(7), guard=await login(1);
if(!platform) console.log('SKIP  platform checks (PLATFORM_CODE not provided; verified separately via control-panel UI)');

// platform reads everything (gated: needs vault-only platform OTP)
if(platform){
const pOrgs=(await platform.from('organizations').select('id,name,kind')).data??[];
ck('platform sees all orgs incl both schools', pOrgs.filter(o=>o.kind==='school').length>=2, pOrgs.map(o=>o.name).join(', '));
const pSet=(await platform.from('org_settings').select('org_id')).data??[];
ck('platform reads all org_settings', pSet.length>=2, `${pSet.length} rows`);}

// school admin scope
const aSet=(await adminA.from('org_settings').select('org_id')).data??[];
ck('school admin A reads only own settings', aSet.length===1 && aSet[0].org_id===ORGA, `${aSet.length} rows`);
const wOwn=await adminA.from('org_settings').update({app_name:'مسار', color_primary:'#0B3D3A', color_accent:'#E8A93D'}).eq('org_id',ORGA).select();
ck('school admin A updates own theme', (wOwn.data??[]).length===1, wOwn.error?.message??'');
const wOther=await adminA.from('org_settings').update({app_name:'x'}).eq('org_id',ORGB).select();
ck('school admin A cannot write org B', (wOther.data??[]).length===0);
const wSub=await adminA.from('org_settings').update({subscription_plan:'pro'}).eq('org_id',ORGA);
ck('school admin cannot change subscription (platform-only)', !!wSub.error, (wSub.error?.message??'').slice(0,80));
// restore theme to defaults for clean demo
await adminA.from('org_settings').update({color_primary:'#10282C', color_accent:'#F2B33D'}).eq('org_id',ORGA);

// SMS guards: reset org A to pristine SMS state first (prior runs may have saved demo credentials)
await adminA.from('org_settings').update({sms_enabled:false, sms_provider:'none', sms_sender_name:null, sms_credentials_secret_id:null}).eq('org_id',ORGA);
const e1=await adminA.from('org_settings').update({sms_enabled:true}).eq('org_id',ORGA);
ck('sms_enabled rejected before credentials', !!e1.error, (e1.error?.message??'').slice(0,60));
const rpc=await adminA.rpc('save_sms_credentials',{p_provider:'taqnyat',p_sender_name:'MASAR-DEMO',p_api_key:'TEST-KEY-NOT-REAL-0001'});
ck('save_sms_credentials RPC stores key in vault', !rpc.error, rpc.error?.message??'');
const row=(await adminA.from('org_settings').select('sms_provider,sms_sender_name,sms_credentials_secret_id,sms_enabled')).data?.[0];
ck('settings show provider + secret ref, value not in table', row?.sms_provider==='taqnyat' && !!row?.sms_credentials_secret_id && !JSON.stringify(row).includes('TEST-KEY'), JSON.stringify(row));
const e2=await adminA.from('org_settings').update({sms_enabled:true}).eq('org_id',ORGA).select();
ck('sms_enabled accepted after credentials saved', (e2.data??[]).length===1, e2.error?.message??'');
const vaultPeek=await adminA.from('org_settings').select('*').eq('org_id',ORGA);
ck('api key value never appears in any client-visible field', !JSON.stringify(vaultPeek.data).includes('TEST-KEY'));
// disable again for clean demo state
await adminA.from('org_settings').update({sms_enabled:false}).eq('org_id',ORGA);

// RPC abuse
const rpc2=await guard.rpc('save_sms_credentials',{p_provider:'taqnyat',p_sender_name:'X',p_api_key:'Y'});
ck('guardian cannot call save_sms_credentials', !!rpc2.error);
const gw=await guard.from('org_settings').update({app_name:'hack'}).eq('org_id',ORGA).select();
ck('guardian cannot write settings', (gw.data??[]).length===0);
const gr=await guard.from('org_settings').select('org_id');
ck('guardian cannot read settings table', (gr.data??[]).length===0 && !!gr.error===false || (gr.data??[]).length===0, `rows=${(gr.data??[]).length} err=${gr.error?.message??'none'}`);

// public theme view
const anon=mk();
const th=(await anon.from('org_theme_public').select('org_id,app_name,color_primary')).data??[];
ck('anon reads org_theme_public (branding only)', th.length>=2, `${th.length} rows`);
const thFull=await anon.from('org_settings').select('org_id');
ck('anon cannot read org_settings', (thFull.data??[]).length===0);

// platform updates subscription for school A
if(platform){
const ps=await platform.from('org_settings').update({subscription_plan:'basic',subscription_valid_until:'2027-12-31'}).eq('org_id',ORGA).select();
ck('platform updates school A subscription', (ps.data??[]).length===1, ps.error?.message??'');}
// school admin B cannot touch org A even via id
const bw=await adminB.from('org_settings').update({app_name:'y'}).eq('org_id',ORGA).select();
ck('admin B cannot write org A settings', (bw.data??[]).length===0);

console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail?1:0);
