use strict;
use warnings;
use Test::More;
use Skein::RNG;
use Skein::Model;
use Skein::Engine;
use Skein::Sample;
use Skein::Rat qw(rat);

my $left = Skein::RNG->new(1234);
my $right = Skein::RNG->new(1234);
is(unpack('H*', $left->bytes(100)), unpack('H*', $right->bytes(100)), 'deterministic byte stream');
for my $bound (1, 2, 3, 1000, '10000000000000000000000000000000001') {
    my $sample = $left->below($bound);
    ok($sample->bcmp(0) >= 0 && $sample->bcmp($bound) < 0, 'arbitrary precision random bound');
}
is($left->bernoulli(0), 0, 'certain false');
is($left->bernoulli(1), 1, 'certain true');
my $model = Skein::Model->from_text('noise a ~ 1/3; noise b ~ 1/4; node x = a ^ b; query q = P(a) given(x);');
my $engine = Skein::Engine->new($model);
my $sampler = Skein::Sample->new($engine, seed => 42);
my $samples = $sampler->draws('q', 50);
for my $noise (@$samples) {
    is($noise->{a} ^ $noise->{b}, 1, 'posterior samples preserve XOR dependence');
}
my $replay = Skein::Sample->new($engine, seed => 42)->draws('q', 50);
is_deeply($samples, $replay, 'posterior draws replay exactly');
my $estimate = Skein::Sample->new($engine, seed => 712)->estimate('q', 1000);
my $exact = rat($estimate->{exact_probability})->numify;
ok(abs($estimate->{estimate} - $exact) < 0.08, 'seeded Monte Carlo agrees with exact answer');
ok($estimate->{interval_95}[0] <= $estimate->{estimate} && $estimate->{interval_95}[1] >= $estimate->{estimate}, 'Wilson interval encloses estimate');
# A Wilson interval must remain in the probability simplex even when
# rounding its center and radius independently crosses 0 or 1.
my $z = 1.95996398454005;
for my $certain (0, 1) {
    my $certain_model = Skein::Model->from_text("noise a ~ $certain; query q = P(a);");
    my $certain_sampler = Skein::Sample->new(Skein::Engine->new($certain_model), seed => 19);
    for my $n (1, 5, 10, 100) {
        my $result = $certain_sampler->estimate('q', $n);
        my ($lo, $hi) = @{$result->{interval_95}};
        is($result->{successes}, $certain * $n, 'deterministic endpoint sample');
        ok($lo >= 0 && $hi <= 1, "Wilson interval remains bounded for $certain with $n draws");
        if ($certain == 0) {
            is($lo, 0, 'zero successes has exact zero lower endpoint');
            ok(abs($hi - $z*$z/($n + $z*$z)) < 1e-14, 'zero successes Wilson upper endpoint');
        } else {
            is($hi, 1, 'all successes has exact one upper endpoint');
            ok(abs($lo - $n/($n + $z*$z)) < 1e-14, 'all successes Wilson lower endpoint');
        }
    }
}
ok(!eval { $left->below(0); 1 }, 'zero random bound rejected');
done_testing;
