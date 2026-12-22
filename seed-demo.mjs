const base="https://ak-traders-pos-system.onrender.com/api/v1";
const j=async(m,p,b,t,h={})=>{const r=await fetch(base+p,{method:m,headers:{"content-type":"application/json",...(t?{authorization:"Bearer "+t}:{}),...h},body:b?JSON.stringify(b):undefined});const d=await r.json().catch(()=>({}));if(!r.ok)throw new Error(m+" "+p+" "+r.status+" "+JSON.stringify(d));return d.data??d};
let auth;
try{auth=await j("POST","/auth/register",{name:"Demo Owner",email:"demo@aktraders.pk",password:"demo12345"})}catch{auth=await j("POST","/auth/login",{email:"demo@aktraders.pk",password:"demo12345"})}
const t=auth.accessToken;
let bizList=await j("GET","/businesses",null,t); bizList=bizList.data||bizList;
let biz=bizList[0]?.business||bizList[0];
if(!biz){const created=await j("POST","/businesses",{name:"AK Traders",currency:"PKR"},t); biz=created.business||created;}
const H={"x-business-id":biz.id||biz._id};
console.log("business:",biz.name,H);
const prods=[["Cooking Oil 5L",240000,285000,24],["Basmati Rice 10kg",360000,420000,15],["Sugar 1kg",15000,17500,120],["Tea Pack 950g",120000,145000,8],["Milk 1L",24000,28000,60],["Flour 10kg",140000,165000,3]];
const existing=await j("GET","/products?limit=100",null,t,H);
const list=existing.data||existing;
for(const [name,cost,price,stock] of prods){if(list.some(x=>x.name===name))continue;{const p=await j("POST","/products",{name,costPrice:cost,salePrice:price,barcode:"PK"+Math.floor(100000+Math.random()*899999)},t,H);
const wh=(await j("GET","/warehouses",null,t,H));const w=(wh.data||wh)[0];
await j("POST","/inventory/adjustments",{productId:p.id||p._id,locationType:"warehouse",locationId:w.id||w._id,quantityDelta:stock,reason:"Opening stock"},t,H);}console.log("seeded products");}
const cust=await j("GET","/customers?limit=10",null,t,H);
if(!(cust.data||cust).length){await j("POST","/customers",{name:"Ahmed Raza",phone:"03001234567"},t,H);await j("POST","/customers",{name:"Fatima Noor",phone:"03007654321"},t,H);console.log("seeded customers");}
console.log("SEED_DONE");
