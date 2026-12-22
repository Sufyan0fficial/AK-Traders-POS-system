import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,warrantyId:{type:oid,ref:"Warranty",required:true,index:true},issue:{type:String,required:true},status:{type:String,enum:["open","in-progress","resolved","rejected"],default:"open"},resolution:{type:String,default:""},createdBy:by},{timestamps:true});
export const WarrantyClaim=mongoose.model("WarrantyClaim",schema);
