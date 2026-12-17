import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm';
import { SUPABASE_URL, SUPABASE_ANON_KEY } from './config.js';
const $=s=>document.querySelector(s), $$=s=>[...document.querySelectorAll(s)];
const configured=SUPABASE_URL.startsWith('https://')&&!SUPABASE_ANON_KEY.includes('PASTE_');
if(configured){
  $('#setupNotice').classList.add('hidden');
}else{
  $('#loginMsg').textContent='Configure config.js with your Supabase URL and publishable key first.';
  $('#setupNotice').classList.remove('hidden');
}
const sb=configured?createClient(SUPABASE_URL,SUPABASE_ANON_KEY):null;
let profile=null, patients=[];
const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const today=()=>new Date().toISOString().slice(0,10);
function formData(f){return Object.fromEntries(new FormData(f).entries())}
function can(roles){return roles.includes(profile?.role)}
function gate(form,roles){$(form).querySelectorAll('input,select,textarea,button').forEach(x=>x.disabled=!can(roles))}
async function message(p){if(p.error)throw p.error;return p.data}
async function refresh(){if(!sb||!profile)return;try{
 const [p,o,b,l,i,m]=await Promise.all([
 sb.from('patients').select('*').order('created_at',{ascending:false}).limit(500),sb.from('opd_visits').select('*,patients(full_name)').order('visit_date',{ascending:false}).limit(100),sb.from('bills').select('*,patients(full_name)').order('created_at',{ascending:false}).limit(100),sb.from('lab_reports').select('*,patients(full_name)').order('created_at',{ascending:false}).limit(100),sb.from('imaging_reports').select('*,patients(full_name)').order('created_at',{ascending:false}).limit(100),sb.from('medicines').select('*').order('medicine_name').limit(500)]);
 [p,o,b,l,i,m].forEach(x=>{if(x.error)throw x.error});patients=p.data||[];
 $('#countPatients').textContent=patients.length;$('#countOpd').textContent=o.data.length;$('#countBills').textContent=b.data.length;
 $$('.patientsSelect').forEach(s=>{const old=s.value;s.innerHTML='<option value="">Select patient</option>'+patients.map(x=>`<option value="${x.id}">${esc(x.patient_code)} — ${esc(x.full_name)}</option>`).join('');s.value=old});
 $('#patientsRows').innerHTML=patients.map(x=>`<tr><td>${esc(x.patient_code)}</td><td>${esc(x.full_name)}</td><td>${esc(x.mobile)}</td><td>${esc(x.gender)}</td><td>${new Date(x.created_at).toLocaleDateString()}</td></tr>`).join('');
 $('#opdRows').innerHTML=o.data.map(x=>`<tr><td>${esc(x.visit_date)}</td><td>${esc(x.patients?.full_name)}</td><td>${esc(x.doctor_name)}</td><td>${esc(x.diagnosis)}</td><td><button type="button" onclick="window.printOpd('${x.id}')">Print</button></td></tr>`).join('');
 $('#billRows').innerHTML=b.data.map(x=>`<tr><td>${esc(x.bill_code)}</td><td>${new Date(x.created_at).toLocaleDateString()}</td><td>${esc(x.patients?.full_name)}</td><td>${esc(x.department)}</td><td>₹${x.total}</td><td>₹${x.paid}</td><td>₹${(x.total-x.paid).toFixed(2)}</td></tr>`).join('');
 $('#labRows').innerHTML=l.data.map(x=>`<tr><td>${new Date(x.created_at).toLocaleDateString()}</td><td>${esc(x.patients?.full_name)}</td><td>${esc(x.test_name)}</td><td>${esc(x.result)}</td></tr>`).join('');
 $('#imagingRows').innerHTML=i.data.map(x=>`<tr><td>${new Date(x.created_at).toLocaleDateString()}</td><td>${esc(x.patients?.full_name)}</td><td>${esc(x.modality)}</td><td>${esc(x.study_name)}</td></tr>`).join('');
 $('#medicineRows').innerHTML=m.data.map(x=>`<tr><td>${esc(x.medicine_name)}</td><td>${esc(x.batch_number)}</td><td>${esc(x.expiry_date)}</td><td>${x.stock_quantity}</td><td>₹${x.sale_price}</td></tr>`).join('');
 }catch(e){alert('Could not load records: '+e.message)}}
async function submit(form,table,roles,mapper=x=>x){$(form).addEventListener('submit',async e=>{e.preventDefault();if(!can(roles)){alert('Your staff role is not allowed to do this.');return}try{const payload=mapper(formData(e.target));const {error}=await sb.from(table).insert(payload);if(error)throw error;e.target.reset();alert('Saved successfully');await refresh()}catch(err){alert('Save failed: '+err.message)}})}
$('#loginForm').addEventListener('submit',async e=>{e.preventDefault();if(!sb)return;const f=formData(e.target);$('#loginMsg').textContent='Signing in…';const {error}=await sb.auth.signInWithPassword({email:f.email,password:f.password});if(error){$('#loginMsg').textContent=error.message;return}await start()});
async function start(){if(!sb)return;const {data:{user}}=await sb.auth.getUser();if(!user){$('#login').classList.remove('hidden');$('#app').classList.add('hidden');$('#userBox').classList.add('hidden');return}const {data,error}=await sb.from('staff_profiles').select('full_name,role,active').eq('user_id',user.id).single();if(error||!data?.active){await sb.auth.signOut();$('#loginMsg').textContent='Staff profile not active. Ask the hospital administrator to configure your role.';return}profile=data;$('#login').classList.add('hidden');$('#app').classList.remove('hidden');$('#userBox').classList.remove('hidden');$('#userEmail').textContent=(data.full_name||user.email)+' · '+data.role;$('#roleLabel').textContent=data.role;
 gate('#patientForm',['admin','reception']);gate('#opdForm',['admin','doctor','reception']);gate('#billForm',['admin','billing','reception']);gate('#labForm',['admin','laboratory']);gate('#imagingForm',['admin','radiology']);gate('#medicineForm',['admin','pharmacy']);await refresh()}
$('#logout').onclick=async()=>{await sb.auth.signOut();profile=null;start()};$('#refresh').onclick=refresh;
$('#nav').onclick=e=>{const b=e.target.closest('[data-target]');if(!b)return;$$('.section').forEach(s=>s.classList.toggle('active',s.id===b.dataset.target));$$('#nav button').forEach(x=>x.classList.toggle('active',x===b))};
submit('#patientForm','patients',['admin','reception'],x=>({...x,patient_code:'PT-'+Date.now()}));
submit('#opdForm','opd_visits',['admin','doctor','reception'],x=>({...x,visit_code:'OPD-'+Date.now(),consultation_fee:Number(x.consultation_fee||0)}));
submit('#billForm','bills',['admin','billing','reception'],x=>({bill_code:'BILL-'+Date.now(),patient_id:x.patient_id,department:x.department,description:x.description,quantity:1,rate:Number(x.total_amount),paid:Number(x.paid_amount||0),payment_mode:x.payment_mode}));
submit('#labForm','lab_reports',['admin','lab'],x=>({report_code:'LAB-'+Date.now(),patient_id:x.patient_id,test_name:x.test_name,sample_type:x.sample_type,verified_by:x.verified_by,result:x.result_text,reference_range:x.reference_range}));
submit('#imagingForm','imaging_reports',['admin','radiology'],x=>({...x,report_code:'IMG-'+Date.now()}));
submit('#medicineForm','medicines',['admin','pharmacy'],x=>({...x,stock_quantity:Number(x.stock_quantity||0),sale_price:Number(x.sale_price||0)}));
if(sb){sb.auth.onAuthStateChange(()=>{});start()}
window.printOpd = async function(id) {
  const w = window.open('', '_blank');
  if (!w) {
    alert('Please allow pop-ups to print OPD slip.');
    return;
  }

  try {
    const {data:x, error} = await sb
      .from('opd_visits')
      .select('*, patients(*)')
      .eq('id', id)
      .single();

    if (error) throw error;

    const p = x.patients || {};

    w.document.write(`
      <!DOCTYPE html>
      <html>
      <head>
        <title>OPD Slip - Prateek Hospital</title>
        <style>
          body { font-family: Arial; padding: 25px; color: #222; }
          h2, h3, p { text-align: center; margin: 5px; }
          hr { margin: 15px 0; }
          table { width: 100%; border-collapse: collapse; }
          td { padding: 9px; border: 1px solid #ccc; }
          .label { font-weight: bold; width: 35%; }
          .sign { margin-top: 65px; text-align: right; }
          @media print { button { display:none; } }
        </style>
      </head>
      <body>
        <h2>PRATEEK HOSPITAL AND RESEARCH CENTRE</h2>
        <p>Near Bhagat Singh Circle, Pilani (Rajasthan) – 333031</p>
        <hr>
        <h3>OPD CONSULTATION SLIP</h3>
        <table>
          <tr><td class="label">Patient Name</td><td>${esc(p.full_name)}</td></tr>
          <tr><td class="label">Patient ID</td><td>${esc(p.patient_code)}</td></tr>
          <tr><td class="label">Mobile</td><td>${esc(p.mobile)}</td></tr>
          <tr><td class="label">Visit Code</td><td>${esc(x.visit_code)}</td></tr>
          <tr><td class="label">Visit Date</td><td>${esc(x.visit_date)}</td></tr>
          <tr><td class="label">Doctor</td><td>${esc(x.doctor_name)}</td></tr>
          <tr><td class="label">Complaints</td><td>${esc(x.complaints)}</td></tr>
          <tr><td class="label">Diagnosis</td><td>${esc(x.diagnosis)}</td></tr>
          <tr><td class="label">Blood Pressure</td><td>${esc(x.blood_pressure)}</td></tr>
          <tr><td class="label">Temperature</td><td>${esc(x.temperature)}</td></tr>
          <tr><td class="label">Prescription / Advice</td><td>${esc(x.prescription)}</td></tr>
          <tr><td class="label">Consultation Fee</td><td>Rs. ${esc(x.consultation_fee)}</td></tr>
        </table>
        <div class="sign">Doctor's Signature</div>
        <script>window.onload = function(){ window.print(); }<\/script>
      </body>
      </html>
    `);

    w.document.close();
  } catch(e) {
    w.close();
    alert('OPD Slip Error: ' + e.message);
  }
};
