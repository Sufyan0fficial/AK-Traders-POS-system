import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,lenderName:{type:String,required:true,trim:true},principal:{...money,min:1},interestRateBps:{type:Number,default:0,min:0},balance:{...money,min:0},startDate:{type:Date,default:Date.now},dueDate:{type:Date,default:null},status:{type:String,enum:["active","closed"],default:"active"},note:{type:String,default:""},createdBy:by},{timestamps:true});
export const Loan=mongoose.model("Loan",schema);
