import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,name:{type:String,required:true,trim:true},category:{type:String,default:""},purchaseCost:{...money,min:0},salvageValue:{...money,min:0},usefulLifeMonths:{type:Number,required:true,min:1},purchaseDate:{type:Date,default:Date.now},status:{type:String,enum:["active","disposed"],default:"active"},note:{type:String,default:""},createdBy:by},{timestamps:true});
export const Asset=mongoose.model("Asset",schema);
