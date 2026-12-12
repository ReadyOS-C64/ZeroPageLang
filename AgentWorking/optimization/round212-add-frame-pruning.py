from pathlib import Path
p=Path('src/codegen/tass64/.r212_loop_probe.zig');s=p.read_text();where=s.index('fn raw(');s=s[:where]+r'''
fn reclaimHelperFrames(a:std.mem.Allocator,program:ast.Program,assembly:[]const u8,shape:recurrence.Shape,root:[]const u8)!?[]u8{
 var graph=try layout.parseForSize(a,assembly);defer graph.deinit(a);if(!graph.complete)return null;
 const drop=try a.alloc(bool,graph.raw.items.len);defer a.free(drop);@memset(drop,false);var changed=false;
 for(shape.helpers[0..shape.helper_count])|maybe_name|{
  const name=maybe_name.?;if(graph.target(name)!=null)continue;
  const f=program.findFunction(name)orelse return null;if(@import("reachability.zig").rootReason(program,f)!=null)return null;
  var plan=try frames.planFunction(a,program,f,.static);defer plan.deinit(a);
  var first:?usize=null;var last:?usize=null;
  for(graph.raw.items,0..)|rawline,i|{
   const text=std.mem.trim(u8,rawline," \t\r");
   if(storage.sectionOwner(text,"static_frame"))|owner|{if(same(owner,name)){if(first!=null)return null;first=i;}}
   else if(first!=null and last==null and std.mem.startsWith(u8,text,"; zeropage_section_end "))last=i+1;
  }
  if(first==null or last==null)continue;
  for(graph.raw.items[first.?..last.?])|rawline|if(layout.label(std.mem.trim(u8,rawline," \t\r")))|label|{
   var found=false;
   for(plan.slots)|slot|{
    const owned=try std.fmt.allocPrint(a,"{s}_{s}",.{name,slot.name});defer a.free(owned);
    if(same(owned,label) and (slot.kind==.param or slot.kind==.local or slot.kind==.compiler_scratch)and slot.size>0 and slot.size<=2){found=true;break;}
   }
   if(!found)return null;
  };
  @memset(drop[first.?..last.?],true);changed=true;
 }
 if(!changed)return null;
 // Remove a frame only as a closed group. No retained address, real value
 // publication or alias root may still name any physical label it contains.
 for(graph.raw.items,0..)|rawline,i|{
  if(!drop[i])continue;const label=layout.label(std.mem.trim(u8,rawline," \t\r"))orelse continue;
  for(graph.raw.items,0..)|other,j|{
   if(drop[j])continue;const text=std.mem.trim(u8,other," \t\r");
   if(text.len==0 or !layout.tokenPresent(text,label))continue;
   if(text[0]!=';'or std.mem.startsWith(u8,text,"; zeropage_private_")or std.mem.startsWith(u8,text,"; zeropage_readonly_parameter_"))return null;
  }
 }
 var out:std.Io.Writer.Allocating=.init(a);defer out.deinit();
 for(graph.raw.items,0..)|line,i|{
  if(drop[i]){if(storage.sectionOwner(std.mem.trim(u8,line," \t\r"),"static_frame"))|owner|try out.writer.print("; zeropage_recurrence_frame_elided owner={s} reason=orphan_private_helper\n",.{owner});continue;}
  try out.writer.print("{s}\n",.{line});
 }
 _=root;return try out.toOwnedSlice();
}
''' +s[where:];needle='''            var final = try layout.parseForSize(a, candidate);''';assert needle in s;s=s.replace(needle,'''            if(try reclaimHelperFrames(a,program,candidate,s,f.name))|reclaimed|{a.free(candidate);candidate=reclaimed;}
'''+needle)
# Budget the complete loaded span so newly removed frame bytes are included.
start=s.index('''            const before_bytes = codeBytes(graph)''');end=s.index('''            if (!final.complete''',start)
s=s[:start]+'''            const before_upper=(try image.residentLayoutUpperBound(a,assembly))orelse{a.free(candidate);continue;};
            const upper=(try image.residentLayoutUpperBound(a,candidate))orelse{a.free(candidate);continue;};
            if(upper>before_upper+32){a.free(candidate);continue;}
'''+s[end:]
import re;s=re.sub(r'\b(orelse|or|and|catch)\b',r' \1 ',s);p.write_text(s)
