use strict;
use warnings;
use Test::More;
use FindBin;

my @tools = qw(accept.pl bench.pl campaign.pl check.pl fresh.pl package.pl verify.pl);
for my $tool (@tools) {
    my $path = "$FindBin::Bin/../tools/$tool";
    my $output = `$^X "$path" --help 2>&1`;
    my $status = $? >> 8;
    is($status, 0, "$tool --help exits 0");
    like($output, qr/Usage: perl tools\/\Q$tool\E/, "$tool --help prints usage");
    unlike($output, qr/Unknown option|cannot read --help/, "$tool --help is not treated as an option or path");
}
done_testing;
