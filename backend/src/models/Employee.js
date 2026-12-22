import mongoose from "mongoose";
const oid=mongoose.Schema.Types.ObjectId;
const biz={type:oid,ref:"Business",required:true,index:true};
const by={type:oid,ref:"User"};
const money={type:Number,default:0,validate:Number.isInteger};
const schema=new mongoose.Schema({businessId:biz,userId:{type:oid,ref:"User",default:null},name:{type:String,required:true,trim:true},email:{type:String,default:""},phone:{type:String,default:""},designation:{type:String,default:""},department:{type:String,default:""},baseSalary:{...money,min:0},joiningDate:{type:Date,default:Date.now},status:{type:String,enum:["active","inactive"],default:"active"},createdBy:by},{timestamps:true});
schema.index({businessId:1,name:1});export const Employee=mongoose.model("Employee",schema);
