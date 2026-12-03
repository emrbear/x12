require 'x12'
require 'test/unit'

# A remittance with thousands of claims under a single LX overflows the stack
# (SystemStackError) with the recursive repeat parsing; the iterative mode handles it.
class Test835ParseLarge < Test::Unit::TestCase

  # Comfortably above the few thousand claims where the recursive parser failed.
  CLAIMS = 8_000

  HEADER = "ISA*00*          *00*          *ZZ*5010TEST       *ZZ*835RECVR       *110930*1105*^*00501*000004592*0*T*:~" \
           "GS*HP*5010TEST*835RECVR*20110930*100718*45920001*X*005010X221A1~" \
           "ST*835*0001~" \
           "BPR*I*57.44*C*CHK************20110930~" \
           "TRN*1*123456789*1123456789~" \
           "N1*PR*PAYER NAME~" \
           "N3*PAYER ADDRESS~" \
           "N4*CINCINNATI*OH*45206~" \
           "N1*PE*PROVIDER NAME*XX*1122334455~" \
           "LX*1~"

  TRAILER = "SE*1*0001~GE*1*45920001~IEA*1*000004592~"

  def claim(i)
    "CLP*CLAIM#{i}*1*100*50*0*12*PAYERCLAIM#{i}*11~" \
    "NM1*QC*1*LAST*FIRST****MI*MEMBER#{i}~" \
    "SVC*HC:90791*100*50**1~" \
    "DTM*472*20260101~" \
    "CAS*CO*45*30~" \
    "CAS*PR*2*20~"
  end

  # Parsed once for all tests: the message is large and slow to parse.
  def setup
    @r = self.class.parsed ||= begin
      message = HEADER + (1..CLAIMS).map { |i| claim(i) }.join + TRAILER
      begin
        X12::Base.iterative_repeats = true
        X12::Parser.new('835.xml').parse('835', message)
      ensure
        X12::Base.iterative_repeats = false
      end
    end
  end

  class << self
    attr_accessor :parsed
  end

  def test_all_claims_are_parsed
    claims = @r.L2000.L2100.to_a
    assert_equal(CLAIMS, claims.size)
    assert_equal('CLAIM1', claims.first.CLP.ClaimSubmittersIdentifier)
    assert_equal("CLAIM#{CLAIMS}", claims.last.CLP.ClaimSubmittersIdentifier)
  end

  def test_repeated_segments_inside_each_claim_are_kept
    service = @r.L2000.L2100.to_a.last.L2110
    assert_equal(2, service.CAS.to_a.size)
    assert_equal(%w[CO PR], service.CAS.to_a.map(&:ClaimAdjustmentGroupCode))
    assert_equal('20260101', service.DTM.Date)
  end

  def test_trailer_is_parsed_after_the_claims
    assert_equal('45920001', @r.GE.GroupControlNumber)
  end
end
