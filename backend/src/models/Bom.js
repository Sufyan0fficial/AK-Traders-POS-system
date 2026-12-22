import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const item=new mongoose.Schema({productId:{type:oid,ref:"Product",required:true},name:{type:String,default:""},qty:{type:Number,required:true,min:0}},{_id:false});
const schema=new mongoose.Schema({businessId:biz,name:{type:String,required:true,trim:true},finishedProductId:{type:oid,ref:"Product",required:true,index:true},outputQty:{type:Number,default:1,min:0.0001},items:{type:[item],required:true},createdBy:by},{timestamps:true});
export const Bom=mongoose.model("Bom",schema);
