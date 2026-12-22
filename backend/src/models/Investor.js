import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,name:{type:String,required:true,trim:true},phone:{type:String,default:""},email:{type:String,default:""},investmentAmount:{...money,min:0},sharePercentBps:{type:Number,default:0,min:0,max:10000},balance:{...money},status:{type:String,enum:["active","inactive"],default:"active"},createdBy:by},{timestamps:true});
export const Investor=mongoose.model("Investor",schema);
