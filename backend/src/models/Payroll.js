import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,employeeId:{type:oid,ref:"Employee",required:true,index:true},periodStart:{type:Date,required:true},periodEnd:{type:Date,required:true},gross:{...money,min:0},allowances:{...money,min:0},deductions:{...money,min:0},advance:{...money,min:0},net:{...money},status:{type:String,enum:["draft","paid"],default:"draft"},paidAt:{type:Date,default:null},accountId:{type:oid,ref:"Account",default:null},transactionId:{type:oid,ref:"Transaction",default:null},createdBy:by},{timestamps:true});
schema.index({businessId:1,employeeId:1,periodStart:1,periodEnd:1},{unique:true});export const Payroll=mongoose.model("Payroll",schema);
