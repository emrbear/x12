require 'x12'
require 'test/unit'

# The iterative repeat parsing must build exactly the same tree as the recursive one.
class TestIterativeRepeats < Test::Unit::TestCase

  HEADER = "ISA*00*          *00*          *ZZ*5010TEST       *ZZ*835RECVR       *110930*1105*^*00501*000004592*0*T*:~" \
           "GS*HP*5010TEST*835RECVR*20110930*100718*45920001*X*005010X221A1~" \
           "ST*835*0001~" \
           "BPR*I*57.44*C*CHK************20110930~" \
           "TRN*1*123456789*1123456789~" \
           "N1*PR*PAYER NAME~" \
           "N3*PAYER ADDRESS~" \
           "N4*CINCINNATI*OH*45206~" \
           "PER*CX**TE*8003030303~" \
           "PER*BL*TECHNICAL CONTACT*TE*8004040404~" \
           "N1*PE*PROVIDER NAME*XX*1122334455~" \
           "LX*1~"

  TRAILER = "PLB*1122334455*20111231*CS:ABC*-10.5*L6:DEF*2~SE*1*0001~GE*1*45920001~IEA*1*000004592~"

  # Claims with a varying number of repeated segments and service lines.
  def claim(i)
    s = "CLP*CLAIM#{i}*#{i.even? ? 22 : 1}*100*50*0*12*PAYERCLAIM#{i}*11~"
    s += "CAS*CO*45*10~" if i % 3 == 0
    s += "NM1*QC*1*LAST*FIRST****MI*MEMBER#{i}~"
    s += "NM1*82*1*PROVIDER*NAME****XX*1234567898~" if i.odd?
    s += "DTM*232*20260101~DTM*233*20260102~"
    (1 + i % 3).times do |line|
      s += "SVC*HC:9079#{line}*100*50**1~DTM*472*20260101~"
      (1 + (i + line) % 3).times { |n| s += "CAS*CO*4#{n}*#{n + 1}0~" }
      s += "AMT*B6*50~" if line.zero?
    end
    s
  end

  def message
    HEADER + (1..60).map { |i| claim(i) }.join + TRAILER
  end

  def parse(iterative)
    X12::Base.iterative_repeats = iterative
    X12::Parser.new('835.xml').parse('835', message)
  ensure
    X12::Base.iterative_repeats = false
  end

  # Every element and repeat in parse order, as [name, parsed text].
  def flatten(element, out = [])
    element.to_a.each do |repeat|
      out << [repeat.name, repeat.parsed_str]
      repeat.nodes.each { |node| flatten(node, out) if node.is_a?(X12::Base) }
    end
    out
  end

  def test_iterative_and_recursive_build_the_same_tree
    recursive = flatten(parse(false))
    iterative = flatten(parse(true))
    assert_equal(60, parse(true).L2000.L2100.to_a.size)
    assert_equal(recursive, iterative)
  end

  def test_recursive_is_the_default
    assert_equal(false, X12::Base.iterative_repeats)
  end
end
