import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,type:{type:String,required:true},title:{type:String,required:true},message:{type:String,default:""},refType:{type:String,default:""},refId:{type:oid,default:null},isRead:{type:Boolean,default:false,index:true},createdBy:by},{timestamps:true});
schema.index({businessId:1,createdAt:-1});export const Notification=mongoose.model("Notification",schema);
