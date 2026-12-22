import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const item=new mongoose.Schema({productId:{type:oid,ref:"Product",required:true},name:{type:String,default:""},qty:{type:Number,required:true},unitCost:{...money}},{_id:false});
const schema=new mongoose.Schema({businessId:biz,bomId:{type:oid,ref:"Bom",required:true,index:true},finishedProductId:{type:oid,ref:"Product",required:true},qty:{type:Number,required:true,min:0.0001},items:{type:[item],default:[]},totalCost:{...money,min:0},unitCost:{...money,min:0},status:{type:String,enum:["completed","cancelled"],default:"completed"},createdBy:by},{timestamps:true});
export const ProductionOrder=mongoose.model("ProductionOrder",schema);
