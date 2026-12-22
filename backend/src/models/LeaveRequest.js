import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,employeeId:{type:oid,ref:"Employee",required:true,index:true},fromDate:{type:Date,required:true},toDate:{type:Date,required:true},type:{type:String,default:"casual"},reason:{type:String,default:""},status:{type:String,enum:["pending","approved","rejected"],default:"pending"},reviewedBy:{type:oid,ref:"User",default:null},createdBy:by},{timestamps:true});
export const LeaveRequest=mongoose.model("LeaveRequest",schema);
