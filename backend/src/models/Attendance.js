import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,employeeId:{type:oid,ref:"Employee",required:true,index:true},date:{type:String,required:true},checkIn:{type:Date,default:null},checkOut:{type:Date,default:null},status:{type:String,enum:["present","absent","leave","half-day"],default:"present"},note:{type:String,default:""},createdBy:by},{timestamps:true});
schema.index({businessId:1,employeeId:1,date:1},{unique:true});export const Attendance=mongoose.model("Attendance",schema);
