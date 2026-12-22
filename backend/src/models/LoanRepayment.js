import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,loanId:{type:oid,ref:"Loan",required:true,index:true},amount:{...money,min:1},date:{type:Date,default:Date.now},note:{type:String,default:""},createdBy:by},{timestamps:true});
export const LoanRepayment=mongoose.model("LoanRepayment",schema);
