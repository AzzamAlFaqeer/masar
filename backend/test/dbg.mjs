import { createClient } from '@supabase/supabase-js';
const c=createClient('https://wdvwhtidcwanttvasaav.supabase.co','sb_publishable_SnI8DimvIwiCoW918IP1DA_oH8gSLNF',{auth:{persistSession:false}});
await c.auth.signInWithOtp({phone:'+966500000003'}); await c.auth.verifyOtp({phone:'+966500000003',token:'123456',type:'sms'});
const r=await c.from('routes').select('id,name,vehicles(plate),drivers(profiles!drivers_profile_id_fkey(full_name)),route_stops(seq,name,lat,lon,student_id),trips(id,status,trip_live(lat,lon,updated_at))');
console.log(JSON.stringify(r).slice(0,600));
const r2=await c.from('routes').select('id,name,vehicles(plate),route_stops(seq,name,lat,lon,student_id),trips(id,status,trip_live(lat,lon,updated_at))');
console.log(JSON.stringify(r2).slice(0,400));
