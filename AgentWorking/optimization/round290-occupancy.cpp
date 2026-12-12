// Exhaust all ternary boards, including states that cannot occur in play.
// A runtime witness for the benchmark inputs, never a compiler permission.
#include "zeropage_peddle.cpp"
#include <array>
#include <cassert>
#include <fstream>
#include <iostream>
#include <vector>

using U = unsigned;
using State = std::array<uint8_t, 64>;
using Writes = std::vector<std::pair<U,U>>;

U occupied(const State &s) {
    return std::count_if(s.begin(), s.begin()+9, [](uint8_t c){return c!=0;});
}
U winner(const State &s) {
    constexpr U lines[][3]={{0,1,2},{3,4,5},{6,7,8},{0,3,6},{1,4,7},{2,5,8},{0,4,8},{2,4,6}};
    for (auto &line:lines) {
        U cell=s[line[0]];
        if (cell && cell==s[line[1]] && cell==s[line[2]]) return cell;
    }
    return 0;
}
void snapshot(State &s) {
    for (U mark:{1u,2u}) {
        U mask=0;
        for (U i=0;i<9;i++) if (s[i]==mark) mask|=1u<<i;
        U at=(mark==1 ? 18 : 38) + 2*s[58];
        assert(at+1<58);
        s[at]=mask;
        s[at+1]=mask>>8;
    }
}

struct Machine:ZeroPagePeddleMachine {
    U game, init, initGame, mode, apply, applyGame, index, trial, board, mark, record, recordGame;
    Writes writes;
    bool active=false, isolated=false;
    U count=0, calls=0, maximum=0, peak=0;
    void load(const char *prg, const char *plan) {
        std::ifstream input(prg,std::ios::binary), params(plan);
        assert(input.get()==1 && input.get()==8);
        input.read((char*)memory+0x801,0x2000);
        assert(input.eof() && input.gcount()>5000);
        assert(params>>game>>init>>initGame>>mode>>apply>>applyGame>>index>>trial>>board>>mark>>record>>recordGame);
        for (U p:{game+64,initGame,applyGame,board,recordGame}) {
            memory[p]=game;
            memory[p+1]=game>>8;
        }
    }
    void write(peddle::u16 at,peddle::u8 value) override {
        if (active) {
            // All writes to the game or through the pointer carrier must
            // stay inside the 64-byte record on binary ABI paths.
            if ((at>=game && at<game+66) || memory[reg.pc0]==0x91) {
                assert(at>=game && at<game+256);
                U offset=at-game;
                if (!isolated) {
                    assert(offset<64);
                    maximum=std::max(maximum,offset);
                }
                writes.emplace_back(offset,value);
            }
        }
        ZeroPagePeddleMachine::write(at,value);
    }
    U run(U fn,const State &s,U seed,bool d=false) {
        std::copy(s.begin(),s.end(),memory+game);
        writes.clear();
        resetCpu();
        setPc(fn);
        setP(0x20|(seed&7)|((seed<<3)&0xc0)|(d?8:0));
        reg.a=seed;reg.x=seed^0x7a;reg.y=seed^0x91;reg.sp=241;
        memory[0x1f2]=0xff;memory[0x1f3]=0x2f;
        active=true;

        clock=0;
        while (reg.pc!=0x3000) {
            assert(clock<100000 && memory[reg.pc]!=0 && reg.sp<=241);
            if (memory[reg.pc]==0x20) ++calls;
            peak=std::max(peak,241u-reg.sp);
            stepInstruction();
        }
        active=false;
        assert(reg.sp==243);
        if (!isolated) assert((memory[game+64]|U(memory[game+65])<<8)==game);
        ++count;
        return reg.a;
    }
    void check(const State &expected) {
        assert(std::equal(expected.begin(),expected.end(),memory+game));
        assert(expected[58]==occupied(expected) && (expected[59]==1||expected[59]==2));
    }
};

int main(int argc,char **argv) {
    assert(argc==3);
    Machine m;
    m.load(argv[1],argv[2]);
    State s{};
    for (U mode=0;mode<256;mode++) {
        s.fill(mode^0xaf);
        m.memory[m.mode]=mode;
        m.run(m.init,s,mode);
        State reset{};
        std::fill(reset.begin()+9,reset.begin()+18,255);
        reset[59]=1;reset[61]=mode;
        m.check(reset);
        assert(m.writes.size()==64);
    }
    U valid=0,invalid=0,trials=0,restored=0,pastEnd=0;
    for (U serial=0;serial<19683;serial++) {
        for (U i=0;i<s.size();i++) s[i]=serial*23+i*47;
        U v=serial;
        for (U i=0;i<9;i++) {s[i]=v%3;v/=3;}
        s[58]=occupied(s);
        s[62]=0;
        for (U turn:{1u,2u}) {
            s[59]=turn;
            State sim=s;
            U best=255;
            Writes expected;
            for (U i=0;i<9;i++) if (!s[i]) {
                sim[i]=turn;
                expected.emplace_back(i,turn);
                U won=winner(sim);
                sim[i]=0;
                expected.emplace_back(i,0);
                if (won==turn) {best=i;break;}
            }
            m.memory[m.mark]=turn;
            assert(m.run(m.trial,s,serial)==best && m.writes==expected);
            m.check(s);
            ++trials;
            restored+=expected.size()/2;
            for (U i=0;i<9;i++) {
                m.memory[m.index]=i;
                m.run(m.apply,s,serial+i);
                State next=s;
                if (s[i]) {
                    next[63]=1;
                    assert(m.writes==Writes({{63,1}}));
                    ++invalid;
                } else {
                    U n=s[58];
                    assert(n<9);
                    next[i]=turn;
                    next[9+n]=i;
                    next[58]=n+1;
                    snapshot(next);
                    // Outcome is opaque to the invariant. Both paths
                    // must preserve a nonempty turn and the new count.
                    next[62]=m.memory[m.game+62];
                    assert(next[62]<=4);
                    if (!next[62]) next[59]=3-turn;
                    next[63]=0;
                    Writes want;
                    for (U at:{i,9+n,58u,20+2*n,21+2*n,40+2*n,41+2*n,62u})
                        want.emplace_back(at,next[at]);
                    if (!next[62]) want.emplace_back(59,next[59]);
                    want.emplace_back(63,0);
                    assert(m.writes==want);
                    ++valid;
                }
                m.check(next);
            }
        }
    }
    for (U n=0;n<=9;n++) for (U turn:{1u,2u}) {
        s.fill(0);
        std::fill(s.begin(),s.begin()+n,turn);
        s[58]=n;s[59]=turn;s[63]=1;
        for (U i=0;i<256;i++) {
            s[62]= i<9 ? 1+(i%4) : 0;
            m.memory[m.index]=i;
            m.run(m.apply,s,i);
            m.check(s);
            assert(m.writes==Writes({{63,1}}));
            ++pastEnd;
        }
    }
    assert(valid==118098 && invalid==236196 && trials==39366 && pastEnd==5120);
    const U cases=m.count, calls=m.calls;
    // Probe the native arithmetic on a fresh image copy for each
    // untrusted count. No out-of-bounds residue can affect another run.
    std::array<uint8_t,65536> clean;
    std::copy_n(m.memory,65536,clean.begin());
    std::array<U,2> firstPointer{256,256}, firstOutside{256,256}, legalMax{};
    m.isolated=true;
    U firstCount=256;
    for (U d:{0u,1u}) for (U n=0;n<256;n++) {
        std::copy(clean.begin(),clean.end(),m.memory);
        s.fill(0);s[58]=n;s[59]=1;
        if (n<=9) std::fill(s.begin(),s.begin()+n,2);
        // Isolated scratch record leaves the real caller and code intact.
        U original=m.game;
        m.game=0x4000;
        for (U slot:{m.recordGame,m.game+64}) {
            m.memory[slot]=0;m.memory[slot+1]=0x40;
        }
        m.run(m.record,s,n,d);
        if (n<=9 && m.memory[m.game+58]!=n) {
            assert(d);
            firstCount=std::min(n,firstCount);
        }
        m.game=original;
        assert(m.writes.size()==4);
        for (auto [offset,value]:m.writes) {
            if (offset>=64) firstOutside[d]=std::min(n,firstOutside[d]);
            if (offset==64||offset==65) firstPointer[d]=std::min(n,firstPointer[d]);
            if (n<=9) legalMax[d]=std::max(legalMax[d],offset);
        }
    }
    assert(legalMax[0]==57 && firstPointer[0]==13);
    assert(legalMax[1]==59 && firstPointer[1]==10 && firstCount<=9);
    std::cout<<"{\"binary_cases\":"<<cases<<",\"real_calls\":"<<calls<<",\"successful_moves\":"<<valid
             <<",\"occupied_rejections\":"<<invalid<<",\"guard_rejections\":"<<pastEnd
             <<",\"ai_trials\":"<<trials<<",\"temporary_marks_restored\":"<<restored
             <<",\"decimal_count_corruption_at\":"<<firstCount<<",\"max_write_offset\":"<<m.maximum<<",\"snapshot_probes\":512,\"snapshot_max_legal_offset\":["
             <<legalMax[0]<<","<<legalMax[1]<<"],\"first_outside\":["<<firstOutside[0]<<","<<firstOutside[1]
             <<"],\"first_pointer\":["<<firstPointer[0]<<","<<firstPointer[1]<<"]}\n";
}
