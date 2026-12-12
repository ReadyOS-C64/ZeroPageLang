from pathlib import Path
p=Path('src/codegen/tass64/.r212_loop_probe.zig');s=p.read_text();where=s.index('fn raw(');s=s[:where]+r'''
fn inClosure(shape:recurrence.Shape,owner:[]const u8,root:[]const u8)bool{
 if(same(owner,root))return true;
 for(shape.helpers[0..shape.helper_count])|name|if(same(name.?,owner))return true;
 return false;
}
fn ordinaryWindow(graph:layout.Analysis,model:storage.Model,shape:recurrence.Shape,root:[]const u8,first:usize,end:usize,depth:usize)bool{
 if(depth>=32 or first>=end)return false;
 const nodes=graph.nodes.items;const scope=nodes[first].scope;
 for(nodes[first..end])|n|{
  if(n.zone!=.code or n.scope!=scope)return false;
  if(layout.label(n.text)!=null)continue;
  const inst=machine.Instruction.parse(n.text)orelse return false;
  if(inst.op==.jsr){
   if(inst.operand!=.direct or inst.operand.direct.offset!=0 or !inClosure(shape,inst.operand.direct.name,root) or same(inst.operand.direct.name,root))return false;
   const entry=graph.target(inst.operand.direct.name)orelse return false;const child_scope=nodes[entry].scope;var stop=entry+1;
   while(stop<nodes.len and nodes[stop].scope==child_scope and !same(nodes[stop].text,"rts")):(stop+=1){}
   if(stop==nodes.len or nodes[stop].scope!=child_scope or (stop+1<nodes.len and nodes[stop+1].scope==child_scope)or !ordinaryWindow(graph,model,shape,root,entry+1,stop,depth+1))return false;
   continue;
  }
  if(layout.conditional(inst.op)or inst.op==.jmp){
   if(inst.operand!=.direct or inst.operand.direct.offset!=0)return false;
   const target=graph.target(inst.operand.direct.name)orelse return false;
   if(target<first or target>=end)return false;
   continue;
  }
  const effect=inst.effects();
  if(effect.barrier or effect.memory==.stack or (effect.reads|effect.writes)&machine.sp!=0)return false;
  switch(inst.operand){
   .none=>{},
   .immediate=>|value|{if((machine.integer(value)orelse return false)>255)return false;},
   .direct=>|ref|{
    const pos=model.resolve(ref,1)orelse return false;const frame=model.frames.items[pos.frame];
    if(!frame.valid or !frame.ordinary_ram or frame.lower<0x200 or frame.upper>0xa000 or !inClosure(shape,frame.owner,root))return false;
   },
   else=>return false,
  }
 }
 return true;
}
''' +s[where:]
s=s.replace('''            const begin = ns[i + 5].index + 1;''', '''            if(!ordinaryWindow(graph,model,s,f.name,i+6,done-3,0))continue;
            const begin = ns[i + 5].index + 1;''')
import re
s=re.sub(r'\b(orelse|or|and|catch)\b',r' \1 ',s);p.write_text(s)
