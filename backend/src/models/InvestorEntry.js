import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,investorId:{type:oid,ref:"Investor",required:true,index:true},type:{type:String,enum:["investment","profit","loss","withdrawal"],required:true},amount:{...money,min:1},date:{type:Date,default:Date.now},note:{type:String,default:""},createdBy:by},{timestamps:true});
export const InvestorEntry=mongoose.model("InvestorEntry",schema);
