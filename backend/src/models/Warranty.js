import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,productId:{type:oid,ref:"Product",required:true,index:true},customerId:{type:oid,ref:"Customer",default:null},saleId:{type:oid,ref:"Sale",default:null},serialNumber:{type:String,default:"",trim:true},startDate:{type:Date,default:Date.now},months:{type:Number,required:true,min:0},expiryDate:{type:Date,required:true},status:{type:String,enum:["active","expired","void"],default:"active"},createdBy:by},{timestamps:true});
schema.index({businessId:1,serialNumber:1});export const Warranty=mongoose.model("Warranty",schema);
