use strict;
use warnings;
use Test::More;
use Skein::CLI;

sub invoke {
    my (@arguments) = @_;
    my ($stdout, $stderr) = ('', '');
    open my $out, '>', \$stdout or die $!;
    open my $err, '>', \$stderr or die $!;
    my $status;
    {
        local *STDOUT = $out;
        local *STDERR = $err;
        $status = Skein::CLI->main(\@arguments);
    }
    return ($status, $stdout, $stderr);
}

my ($status, $stdout, $stderr) = invoke('definitely-not-a-command');
is($status, 2, 'unknown command without a model exits 2');
is($stdout, '', 'unknown command does not print a result');
like($stderr, qr/unknown command 'definitely-not-a-command'/, 'unknown command is named');
unlike($stderr, qr/missing input path/, 'unknown command is not reported as a missing input');

($status, $stdout, $stderr) = invoke('run');
is($status, 2, 'known command without a model still exits 2');
like($stderr, qr/missing input path/, 'known command without a model still reports the missing input');

done_testing;
