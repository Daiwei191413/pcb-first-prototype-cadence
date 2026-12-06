# Read an isolated snapshot. Launch through check_capture_sheet.py.
if {$argc != 3} {error "Expected DSN snapshot, page name and native DLL"}
load [lindex $argv 2] DboTclWriteBasic
fconfigure stdout -encoding utf-8
proc cs {v} {DboTclHelper_sMakeCString $v}
proc val {o m} {set s [cs {}];$o $m $s;DboTclHelper_sGetConstCharPtr $s}
proc xy {p} {list [DboTclHelper_sGetCPointX $p] [DboTclHelper_sGetCPointY $p]}
set st [DboState]
set sess [DboTclHelper_sCreateSession]
set d [$sess GetDesignAndSchematics [cs [file normalize [lindex $argv 0]]] $st]
if {$d eq "NULL" || [$st Failed]} {error "Could not load design"}
set sch [$d GetRootSchematic $st]
if {$sch eq "NULL"} {error "Missing root schematic"}
puts "ROOT\t[val $sch GetName]"
set pages [$sch NewPagesIter $st]
for {set p [$pages NextPage $st]} {$p ne "NULL"} {set p [$pages NextPage $st]} {
 set name [val $p GetName]
 puts "PAGE\t$name"
 set gr [$p NewCommentGraphicsIter $st]
 set n 0;for {set g [$gr NextCommentGraphic $st]} {$g ne "NULL"} {set g [$gr NextCommentGraphic $st]} {incr n}
 puts "GRAPHICS\t$name\t$n"
 delete_DboPageCommentGraphicsIter $gr
 if {$name ne [lindex $argv 1]} {continue}
 set pi [$p NewPartInstsIter $st]
 for {set q [$pi NextPartInst $st]} {$q ne "NULL"} {set q [$pi NextPartInst $st]} {
  set ref [val $q GetReference]
  puts "PART\t$ref\t[val $q GetPartValue]"
  foreach k {{PCB Footprint} MPN LCSC Footprint_Status Package_Proposed Assembly} {
   set sv [cs {}];$q GetEffectivePropStringValue [cs $k] $sv
   puts "PROP\t$ref\t$k\t[DboTclHelper_sGetConstCharPtr $sv]"
  }
  set it [$q NewPinsIter $st]
  for {set a [$it NextPin $st]} {$a ne "NULL"} {set a [$it NextPin $st]} {
   set n [$a GetNet $st];set net {};if {$n ne "NULL"} {set net [val $n GetNetName]}
   puts "PIN\t$ref\t[val $a GetPinNumber]\t$net\t[$a GetPinType $st]\t[$a GetIsNoConnect $st]\t[xy [$a GetOffsetHotSpot $st]]"
  }
  delete_DboPartInstPinsIter $it
 }
 delete_DboPagePartInstsIter $pi
 set wi [$p NewWiresIter $st]
 for {set w [$wi NextWire $st]} {$w ne "NULL"} {set w [$wi NextWire $st]} {
  set a [$w GetStartPoint $st]; set b [$w GetEndPoint $st]
  puts "WIRE\t[DboTclHelper_sGetConstCharPtr [DboWire_sGetNetName $w $st]]\t[xy [$w GetStartPoint $st]]\t[xy [$w GetEndPoint $st]]\t[$w GetPointCount $st]\t[$w PointIsJunction $a $st]\t[$w PointIsJunction $b $st]"
 }
 delete_DboPageWiresIter $wi
 set gi [$p NewGlobalsIter $st]
 for {set g [$gi NextGlobal $st]} {$g ne "NULL"} {set g [$gi NextGlobal $st]} {
  set net [$g GetNet $st];set nn {};if {$net ne "NULL"} {set nn [val $net GetNetName]}
  puts "GLOBAL\t[val $g GetName]\t[xy [$g GetOffsetHotSpot $st]]\t$nn"
 }
 delete_DboPageGlobalsIter $gi
}
delete_DboSchematicPagesIter $pages
delete_DboSession $sess

