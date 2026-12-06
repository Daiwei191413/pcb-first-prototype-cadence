# Standalone tclsh only. Do not source this script inside Capture.
# ZD9037 A02 worked example; write only a NEW D: working copy.
# tclsh zd9037_a02_example.tcl new_work.dsn approved_block_baseline.dsn [capture_dir]
if {$argc < 2 || $argc > 3} {error "Expected new work DSN, approved block DSN and optional Capture directory"}
set captureDir [lindex $argv 2]
if {$captureDir eq ""} {set captureDir {D:/Cadence/SPB_16.6/tools/capture}}
load [file join $captureDir orDb_Dll_Tcl.dll] DboTclWriteBasic
proc cs {s} {DboTclHelper_sMakeCString $s}
proc pt {x y} {DboTclHelper_sMakeCPoint $x $y}
proc check {s op} {if {[$s Failed]} {error $op}}
proc obj {x op} {if {$x eq "NULL" || $x eq ""} {error $op};return $x}
proc face {n {b 400}} {DboTclHelper_sMakeLOGFONT {Microsoft YaHei} $n 0 0 0 $b 0 0 0 134 0 0 0 0}
proc line {p x y u v} {global st;obj [$p NewLine $st [pt $x $y] [pt $u $v]] "symbol graphic line"}
set output [file normalize [lindex $argv 0]]
if {![string match -nocase {D:/*} $output] || [file exists $output]} {error "Expected a new working design on D"}
file copy [file normalize [lindex $argv 1]] $output
set st [DboState]
set sess [DboTclHelper_sCreateSession]
set d [obj [$sess GetDesignAndSchematics [cs $output] $st] design]
set sch [obj [$d GetRootSchematic $st] root]
if {[$sch GetPage [cs ZD9037_BLOCK_DIAGRAM] $st] eq "NULL"} {error "Baseline page missing"}
if {[$sch GetPage [cs ZD9037_SCHEMATIC] $st] ne "NULL"} {error "Target page already exists in supplied baseline"}
set page [obj [$sch NewPage $st [cs ZD9037_SCHEMATIC] 1] page]
$page SetPageSizeInfo 1820 1030 10 0
set color $::DboValue_DEFAULT_OBJECT_COLOR
set rot $::DboValue_NOROTATION
set font [face -180]
set small [face -140]
set heading [face -260 700]
$d SetDefaultFont $::DboLib_DEFAULT_FONT_PINNAME [face -144]
$d SetDefaultFont $::DboLib_DEFAULT_FONT_PINNUMBER [face -132]
proc symbol {kind prefix pins} {
 global d st symbols
 set p [obj [$d NewPart [cs $kind] $st] $kind]
 set package [obj [$d NewPackage [cs $kind] $st] package]
 set cell [obj [$d NewCell [cs $kind] $st] cell]
 check [$cell AddPart $p] addpart
 $p SetCellPtr $cell
 $p SetPackagePtr $package
 $package SetReferenceTemplate [cs "${prefix}?"]
 set dev [obj [$package NewDevice [cs {}] 0 $cell $st] device]
 set i 0
 foreach spec $pins {
  foreach {number name bx by hx hy type} $spec break
  set idx [DboTclHelper_sMakeInt $i]
  check [$dev NewPinNumber [cs $number] $idx] "$kind pin $number"
  obj [$p NewSymbolPinScalar $st [cs $name] [set ::DboValue_$type] [pt $bx $by] [pt $hx $hy] 1 [DboTclHelper_sGetInt $idx]] pin
  incr i
 }
 $p SetPartValue [cs $kind]
 $p SetReference [cs "${prefix}?"]
 $p SetPinNumbersAreVisible [expr {$prefix eq "U" || $kind eq "PWR_HEADER"}]
 $p SetPinNamesAreVisible [expr {$prefix eq "U" || $kind eq "PWR_HEADER"}]
 switch -- $kind {
  CAP_H {line $p -8 -20 -8 20;line $p 8 -20 8 20}
  CAP_V {line $p -20 -8 20 -8;line $p -20 8 20 8}
  RES_V {$p NewBox $st [pt -12 -28] [pt 12 28]}
  IND_V {
   set prev [list 0 -40]
   for {set i 0} {$i<4} {incr i} {
    for {set j 1} {$j<=12} {incr j} {
     set x [expr {int(round(16*sin($j*3.14159265359/12)))}]
     set y [expr {-40 + 20*$i + int(round(20.0*$j/12))}]
     line $p [lindex $prev 0] [lindex $prev 1] $x $y
     set prev [list $x $y]
    }
   }
  }
  ZD9037 {$p NewBox $st [pt 0 0] [pt 360 180]}
  PWR_HEADER {$p NewBox $st [pt -115 -25] [pt 0 65]}
  default {
   set prev {}
   for {set i 0} {$i<=30} {incr i} {
    set t [expr {(38.0+284.0*$i/30)*3.14159265359/180}]
    set x [expr {int(round(23*cos($t)))}]
    if {$kind eq "SMA_OUT"} {set x [expr {-$x}]}
    set y [expr {int(round(23*sin($t)))}]
    if {[llength $prev]} {line $p [lindex $prev 0] [lindex $prev 1] $x $y}
    set prev [list $x $y]
   }
  }
 }
 check [$d SavePart $p] "symbol $kind"
 set symbols($kind) [list $p $dev]
}
symbol CAP_H C {{1 A -8 0 -40 0 PAS} {2 B 8 0 40 0 PAS}}
symbol CAP_V C {{1 A 0 -8 0 -40 PAS} {2 B 0 8 0 40 PAS}}
symbol RES_V R {{1 A 0 -28 0 -50 PAS} {2 B 0 28 0 50 PAS}}
symbol IND_V L {{1 A 0 -40 0 -60 PAS} {2 B 0 40 0 60 PAS}}
symbol SMA_IN J {{1 CENTER 0 0 40 0 PAS} {2 SHELL 0 23 0 50 PAS}}
symbol SMA_OUT J {{1 CENTER 0 0 -40 0 PAS} {2 SHELL 0 23 0 50 PAS}}
symbol PWR_HEADER J {{1 +5V 0 0 30 0 PAS} {2 GND 0 40 30 40 PAS}}
symbol ZD9037 U {{1 NC 30 180 30 220 PAS} {2 RFIN 0 80 -40 80 DBO_IN} {3 NC 90 180 90 220 PAS} {4 NC 150 180 150 220 PAS} {5 NC 210 180 210 220 PAS} {6 SHDN 360 140 400 140 DBO_IN} {7 RFOUT/VDD 360 80 400 80 DBO_OUT} {8 NC 270 180 270 220 PAS} {9 EP 330 180 330 220 POWER}}
proc prop {p key value} {check [$p SetEffectivePropStringValue [cs $key] [cs $value]] "property $key"}
proc place {ref kind value x y dx dy fp note args} {
 global symbols page st rot color font
 foreach {sym dev} $symbols($kind) break
 set o [obj [$page NewPlacedInst $st [cs $ref] [cs $kind] $sym $dev [pt $x $y]] $ref]
 check [$o SetReference [cs $ref]] reference
 check [$o SetPartValue [cs $value]] value
 $o SetIsPrimitiveProp $::DboValue_PRIMITIVE
 if {$fp ne ""} {prop $o {PCB Footprint} $fp}
 prop $o Footprint_Status $note
 prop $o Assembly FIT
 foreach {k v} $args {prop $o $k $v}
 foreach {key off} {{Part Reference} 0 Value 29} {
  set dp [obj [$o NewDisplayProp $st [cs $key] [pt $dx [expr {$dy+$off}]] $rot $font $color] label]
  $dp SetDisplayType $::DboValue_VALUE_ONLY
 }
}
set fixed {Fixed V1.0 geometry for proposed size; final component and land compatibility pending}
place J1 SMA_IN SMA_IN 130 540 -36 -88 {} {HOLD: logical pin 2 is shell; map all physical shield lands from verified footprint} MPN BWSMA-KE-P001 LCSC C496550 Manufacturer {Bat Wireless} Source {C496550 mechanical drawing} Interface {50 Ohm}
place J2 SMA_OUT SMA_OUT 1650 540 -54 -88 {} {HOLD: logical pin 2 is shell; map all physical shield lands from verified footprint} MPN BWSMA-KE-P001 LCSC C496550 Manufacturer {Bat Wireless} Source {C496550 mechanical drawing} Interface {50 Ohm}
place J3 PWR_HEADER {+5 V IN} 280 210 -91 -91 {} {HOLD: PTH footprint to verify} MPN PZ254V-11-02P LCSC C492401 Manufacturer XFCN Pin_Assignment {Design assignment: 1=+5 V, 2=GND}
place U1 ZD9037 ZD9037 700 460 137 8 {} {HOLD: final verified DFN footprint; exposed pad=9} MPN ZD9037 Package {DFN 2x2-8 + EP} Source {ZD9037 V1.2.0 pp.1,4,7; low-band Excel application drawing}
place C1 CAP_H {10 nF} 390 540 -27 -95 SC0402 $fixed Package_Proposed 0402 Function {Input DC block}
place C2 CAP_H {10 nF} 1430 540 -27 -95 SC0402 $fixed Package_Proposed 0402 Function {Output DC block}
place C3 CAP_V {10 nF} 840 300 31 -23 SC0402 $fixed Package_Proposed 0402 Function {Supply decoupling}
place C4 CAP_V {100 nF} 560 300 31 -23 SC0402 $fixed Package_Proposed 0402 Function {Supply decoupling}
place L1 IND_V {390 nH} 1240 360 35 -29 SL0603 $fixed Package_Proposed 0603 MPN_Status {TBD: operating band, SRF, impedance, current and DCR to verify}
place R1 RES_V {20 kOhm} 1230 760 37 -30 SR0402 $fixed Package_Proposed 0402 Function {SHDN pull-down; always on}
set lib [$sess GetLib [cs [file join $captureDir library capsym.olb]] $st]
set srcsym [$lib GetGlobalSymbol [cs GND] $st]
obj [$d CopySymbol $srcsym [cs GND] $st] copyGround
set gsym [obj [$d GetGlobalSymbol [cs GND] $st] GND]
check [$d SaveGlobalSymbol $gsym] saveGround
proc gnd {x y} {global page st rot gsym;obj [$page NewGlobal $st [cs GND] $gsym [pt [expr {$x-10}] $y] $rot] "ground $x,$y"}
proc wire {x y u v {net {}}} {
 global page st rot color small
 set a [pt $x $y];set b [pt $u $v]
 set w [obj [$page NewWireScalar $st $a $b] "wire $x $y $u $v"]
 if {[$w GetPointCount $st]==0} {check [$w NewPoint $a] first;check [$w NewPoint $b] last}
 if {[$w GetPointCount $st]!=2} {error "incorrect wire point count"}
 check [$w ConnectInitialization $a $b] "associate wire endpoints"
 set minx [expr {($x<$u?$x:$u)-2}];set miny [expr {($y<$v?$y:$v)-2}]
 set maxx [expr {($x>$u?$x:$u)+2}];set maxy [expr {($y>$v?$y:$v)+2}]
 $w SetBoundingBox [DboTclHelper_sMakeCRect $minx $miny $maxx $maxy]
 $w SetBoundingBoxDirty 0
 $w SetLineWidth $::DboValue_MEDIUM_WIDTH
 if {$net ne "" && $net ne "GND"} {
 set ax [expr {($x+$u)/2-20}];set ay [expr {$y-30}]
 if {$net eq "RFOUT_VDD"} {set ax [expr {$x+5}]}
 if {$net eq "RF_OUT"} {set ax [expr {$x+33}]}
 obj [$w NewAlias $st [cs $net] [pt $ax $ay] $small $rot $color] alias
}
}
wire 170 540 350 540 RF_IN
wire 430 540 660 540 RFIN
wire 1100 540 1240 540 RFOUT_VDD
wire 1240 540 1390 540
wire 1470 540 1610 540 RF_OUT
wire 310 210 560 210 +5V
wire 560 210 840 210
wire 840 210 1240 210
wire 1240 210 1240 300
wire 1240 420 1240 540
wire 560 210 560 260
wire 840 210 840 260
foreach x {560 840} {gnd $x 370;wire $x 340 $x 370 GND}
wire 310 250 350 250
gnd 350 300
wire 350 250 350 300 GND
foreach x {130 1650} {gnd $x 650;wire $x 590 $x 650 GND}
wire 1100 600 1230 600 SHDN
wire 1230 600 1230 710
gnd 1230 860
wire 1230 810 1230 860 GND
set last {}
foreach x {730 790 850 910 970 1030} {
 wire $x 680 $x 750
 if {$last ne ""} {wire $last 750 $x 750}
 set last $x
}
gnd 910 810
wire 910 750 910 810 GND
foreach {x y} {560 210 840 210 1240 540 790 750 850 750 910 750 970 750} {$page AddJunctionToWire [pt $x $y] $st}
proc note {x y width msg face} {
 global page st rot
 set r [DboTclHelper_sMakeCRect $x $y [expr {$x+$width}] [expr {$y+32}]]
 obj [$page NewGraphicCommentTextInst $st $r [pt $x $y] [cs $msg] $face $rot] note
}
note 76 44 1260 "ZD9037 \u5355\u7ea7\u4f4e\u566a\u58f0\u653e\u5927\u5668   /   \u7535\u6c14\u539f\u7406\u56fe" $heading
note 1240 52 493 {A02   |   100-512 MHz   |   5 V DC} $font
note 88 935 1130 {Pin 9 (EP) connects to GND. R1 holds SHDN low for always-on operation. External shutdown R2 is omitted.} $small
note 88 968 1460 {J1/J2: BWSMA-KE-P001 (C496550), center = 1, shell = 2 (logical). J3: PZ254V-11-02P (C492401), pin 1 = +5 V.} $small
$page MarkModified
check [$sch SavePage $page] page
check [$d SaveSchematic $sch] schematic
check [$sess SaveDesign $d] design
delete_DboSession $sess
puts "Written $output"
exit 0

