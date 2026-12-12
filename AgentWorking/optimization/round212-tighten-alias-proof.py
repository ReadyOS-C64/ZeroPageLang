from pathlib import Path
p=Path('src/codegen/tass64/.r212_loop_probe.zig');s=p.read_text();start=s.index('fn internalAlias(');end=s.index('fn privateReferences(',start);s=s[:start]+r'''
fn internalAlias(text:[]const u8,program:ast.Program,shape:recurrence.Shape,root:[]const u8,actual:[]const u8)?[]const u8{
 const word=std.mem.startsWith(u8,text,"; zeropage_readonly_parameter_word_alias ");
 if(!word and !std.mem.startsWith(u8,text,"; zeropage_readonly_parameter_alias "))return null;
 var tokens=std.mem.tokenizeAny(u8,text," \t");_=tokens.next();_=tokens.next();
 const names=[_][]const u8{"caller","owner","binding","label","actual","width","read_mask"};var fields:[7]?[]const u8=@splat(null);
 while(tokens.next())|token|{
  const eq=std.mem.indexOfScalar(u8,token,'=')orelse return null;var known=false;
  for(names,0..)|name,i|if(same(token[0..eq],name)){if(fields[i]!=null or eq+1==token.len)return null;fields[i]=token[eq+1..];known=true;break;};
  if(!known)return null;
 }
 for(fields[0..6])|value|if(value==null)return null;
 const c=fields[0].?;const o=fields[1].?;const b=fields[2].?;const l=fields[3].?;
 if(!same(fields[4].?,actual)or !same(fields[5].?,"2")or (word!=(fields[6]!=null)))return null;
 if(fields[6])|mask|if(!same(mask,"1")and !same(mask,"2")and !same(mask,"3"))return null;
 if(!inClosure(shape,c,root)or !inClosure(shape,o,root)or same(o,root)or l.len!=o.len+1+b.len or !std.mem.startsWith(u8,l,o)or l[o.len]!='_'or !same(l[o.len+1..],b))return null;
 const f=program.findFunction(o)orelse return null;for(f.params)|param|if(same(param.name,b)and param.ty==.u16)return l;return null;
}
''' +s[end:];old='''            if (internalAlias(text, program, shape, root)) continue;''';assert old in s;s=s.replace(old,r'''
            if(internalAlias(text,program,shape,root,label.key_ptr.*))|formal|{
                // A definition is not a value snapshot. Its formal must have
                // no retained physical or metadata consumer outside the closed computation.
                var private=true;
                for(graph.raw.items,0..)|other,j|{
                    if(allowed[j]or j==i)continue;
                    const use=std.mem.trim(u8,other," \t\r");
                    if(use.len==0 or !layout.tokenPresent(use,formal))continue;
                    if(use[0]!=';'or std.mem.startsWith(u8,use,"; zeropage_private_")or std.mem.startsWith(u8,use,"; zeropage_readonly_parameter_"))private=false;
                }
                if(private)continue;
            }
''');import re;s=re.sub(r'\b(orelse|or|and|catch)\b',r' \1 ',s);p.write_text(s)
