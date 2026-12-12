from pathlib import Path
w=Path('build/opt-after/round212');out=Path('tests/fixtures/emu/lang/pass/optimization_reference')
def oracle(seed,count):
 state=seed
 for i in range(count):state=(2*state+9*i+0x305)&65535
 return state
cases=[(0x1234,0),(0xffff,1),(0x8001,2),(0x1234,15),(0xabcd,16),(1,17),(0xffff,255),(0x3456,1),(0x4567,0)]
for mode in('static','stack','scalars'):
 convention=' callconv(.stack)'if mode=='stack'else''
 config='''memory {
    region inputs: c64 at 0xc100 size 4;
    image prg { address_limit = 0xc000; }
'''
 if mode=='stack':config+='    region frames: c64 at 0xc800 size 256;\n    stack in frames;\n'
 if mode=='scalars':config+='    zero_page { profile = .kernal; allocation = .scalars; }\n'
 config+='}\n'
 src='// Runtime inputs prevent constant-folding; repeated calls retain source-owned storage.\nconst test6502 = @import("test6502");\n'+config+f'''
fn mix(word: u16, salt: u16){convention} u16 {{
    const adjusted: u16 = salt + 0x305;
    return word + adjusted;
}}
fn update(state: u16, input: u16){convention} u16 {{
    var delta: u16 = input;
    delta = delta + delta;
    delta = delta + delta;
    const left: u16 = state + delta;
    const right: u16 = mix(left, input);
    return right + left;
}}
fn run(seed: u16, count: u8) u16 {{
    var state: u16 = seed;
    var i: u16 = 0;
    while (i < count) {{
        state = update(state, i);
        i += 1;
    }}
    return state;
}}
export fn main() void {{
    const seed: *volatile u16 = @ptrFromInt(0xc100);
    const count: *volatile u8 = @ptrFromInt(0xc102);
'''
 for i,(seed,count)in enumerate(cases,1):src+=f'    seed.* = {seed}; count.* = {count};\n    test6502.expectEqualU16({i}, {oracle(seed,count)}, run(seed.*, count.*));\n'
 src+='    test6502.pass();\n}\n';path=out/('closed_affine_recurrence_'+mode+'.zp64');assert not path.exists();path.write_text(src)
(w/'fixture-cases.json').write_text(__import__('json').dumps([dict(seed=s,count=n,expected=oracle(s,n))for s,n in cases],indent=2)+'\n')
