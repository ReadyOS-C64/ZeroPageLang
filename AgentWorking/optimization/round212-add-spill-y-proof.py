from pathlib import Path
p=Path('src/codegen/tass64/.r212_loop_probe.zig');s=p.read_text();where=s.index('fn ordinaryWindow(');s=s[:where]+r'''
fn balancedSpills(a:std.mem.Allocator,graph:layout.Analysis,first:usize,end:usize)!bool{
 const levels=try a.alloc(u8,end-first+1);defer a.free(levels);levels[0]=0;
 for(graph.nodes.items[first..end],0..)|node,j|{
  var depth=levels[j];
  if(machine.Instruction.parse(node.text))|inst|{
   if(inst.op==.pha){if(depth==16)return false;depth+=1;}
   if(inst.op==.pla){if(depth==0)return false;depth-=1;}
  }
  levels[j+1]=depth;
 }
 if(levels[end-first]!=0)return false;
 for(graph.nodes.items[first..end],first..)|node,i|{
  const inst=machine.Instruction.parse(node.text)orelse continue;
  if(!layout.conditional(inst.op)and inst.op!=.jmp)continue;
  if(inst.operand!=.direct or inst.operand.direct.offset!=0)return false;
  const target=graph.target(inst.operand.direct.name)orelse return false;
  if(target<first or target>=end or levels[target-first]!=levels[i-first+1])return false;
 }
 return true;
}
''' +s[where:]
s=s.replace('''fn ordinaryWindow(graph: layout.Analysis, model: storage.Model, shape: recurrence.Shape, root: []const u8, first: usize, end: usize, depth: usize, steps: *usize) bool {''', '''fn ordinaryWindow(a:std.mem.Allocator,graph: layout.Analysis, model: storage.Model, shape: recurrence.Shape, root: []const u8, first: usize, end: usize, depth: usize, steps: *usize,y_preserved:*bool) anyerror!bool {''')
s=s.replace('''    if (depth >= 32 or first >= end) return false;''','''    if (depth >= 32 or first >= end or !try balancedSpills(a,graph,first,end)) return false;''')
s=s.replace('''!ordinaryWindow(graph, model, shape, root, entry + 1, stop, depth + 1, steps)''','''!try ordinaryWindow(a,graph, model, shape, root, entry + 1, stop, depth + 1, steps,y_preserved)''')
s=s.replace('''        const effect = inst.effects();
        if (effect.barrier''','''        const effect = inst.effects();
        if(effect.writes&machine.y!=0)y_preserved.*=false;
        if(inst.op==.pha or inst.op==.pla){if(inst.operand!=.none)return false;continue;}
        if (effect.barrier''')
s=s.replace('''or !returnLowInY(graph, program, ns[done - 6].text)''','')
s=s.replace('''            if (!ordinaryWindow(graph, model, s, f.name, i + 6, done - 3, 0, &audit_steps)) continue;''','''            var y_preserved=true;
            if (!try ordinaryWindow(a,graph, model, s, f.name, i + 6, done - 3, 0, &audit_steps,&y_preserved)) continue;
            if(!y_preserved and !returnLowInY(graph,program,ns[done-6].text))continue;''')
s=s.replace('''shift: u4, k: u16) !void''','''shift: u4, k: u16,preserve_y:bool) !void''')
s=s.replace('''    // s[n] = 2^n*(seed+a+b) - a*n - (a+b), modulo 65536.''','''    // s[n] = 2^n*(seed+a+b) - a*n - (a+b), modulo 65536.
    if(preserve_y)try w.print("    sty {s}+1\\n",.{index});''')
s=s.replace('''    // Restore original final induction storage''', '''    if(preserve_y)try w.print("    ldy {s}+1\\n    lda #0\\n    sta {s}+1\\n",.{index,index});
    // Restore original final induction storage''')
s=s.replace('''s.update.index +% s.update.constant);''','''s.update.index +% s.update.constant,y_preserved);''')
import re;s=re.sub(r'\b(orelse|or|and|catch)\b',r' \1 ',s);p.write_text(s)
