from pathlib import Path
p=Path('src/codegen/tass64/.r212_loop_probe.zig');s=p.read_text();where=s.index('fn raw(');s=s[:where]+r'''
fn privateReferences(a:std.mem.Allocator,graph:layout.Analysis,model:storage.Model,shape:recurrence.Shape,root:[]const u8,begin:usize,end:usize)!bool{
 const allowed=try a.alloc(bool,graph.raw.items.len);defer a.free(allowed);@memset(allowed,false);@memset(allowed[begin..end],true);
 var active=false;
 for(graph.raw.items,0..)|rawline,i|{
  const text=std.mem.trim(u8,rawline," \t\r");
  if(storage.sectionOwner(text,"code"))|owner|active=inClosure(shape,owner,root) and !same(owner,root)
  else if(std.mem.startsWith(u8,text,"; zeropage_section_end "))active=false;
  if(active)allowed[i]=true;
 }
 var labels=model.labels.iterator();
 while(labels.next())|label|{
  const frame=model.frames.items[label.value_ptr.frame];
  if(same(frame.owner,root)or !inClosure(shape,frame.owner,root))continue;
  for(graph.raw.items,0..)|rawline,i|{
   if(allowed[i])continue;
   const text=std.mem.trim(u8,rawline," \t\r");
   if(text.len==0 or !layout.tokenPresent(text,label.key_ptr.*))continue;
   if(layout.label(text))|defined|{if(same(defined,label.key_ptr.*))continue;}
   if(text[0]!=';'or std.mem.startsWith(u8,text,"; zeropage_private_")or std.mem.startsWith(u8,text,"; zeropage_readonly_parameter_"))return false;
  }
 }
 return true;
}
''' +s[where:];needle='''            const end = ns[done].index;''';assert needle in s;s=s.replace(needle,needle+'''\n            if(!try privateReferences(a,graph,model,s,f.name,begin,end))continue;''');import re;s=re.sub(r'\b(orelse|or|and|catch)\b',r' \1 ',s);p.write_text(s)
p=Path('src/.r212_machine_tests.zig');s=p.read_text();needle='''        .{ "main:\\n", "main:\\n    jsr while_0_top\\n" },''';assert needle in s;s=s.replace(needle,needle+'''
        .{ "main:\\n", "main:\\n    lda workload_update_left\\n" },
        .{ "main:\\n", "main:\\n; zeropage_private_parameter_store caller=main owner=other binding=x label=other_x byte=0 memory=workload_update_left\\n" },''');p.write_text(s)
