use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use File::Spec;
use File::Path qw(make_path);
use Skein::CLI;

my $dir = tempdir(CLEANUP => 1);
my $blocker = File::Spec->catfile($dir, 'blocker');
open my $fh, '>', $blocker or die $!;
print {$fh} "file";
close $fh;
my $existing = File::Spec->catdir($dir, 'existing-dir');
make_path($existing);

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
    return ($status, $stderr);
}

my $under_file = File::Spec->catfile($blocker, 'out.json');
for my $command ('run', 'report', 'certificate') {
    my ($status, $stderr) = invoke($command, 'examples/rack.sk', '--out', $under_file);
    is($status, 2, "$command exits 2 when the output directory cannot be created");
    like($stderr, qr/cannot create output directory/, "$command explains the output directory failure");
    unlike($stderr, qr/ at \S+ line \d+/, "$command does not leak a Perl source location");
}

my ($status, $stderr) = invoke('run', 'examples/rack.sk', '--out', $existing);
is($status, 2, 'exits 2 when --out names an existing directory');
like($stderr, qr/cannot write output .*is a directory/, 'explains that --out is a directory');
unlike($stderr, qr/ at \S+ line \d+/, 'directory failure does not leak a Perl source location');
is_deeply([glob(File::Spec->catfile($existing, '.skein-*'))], [], 'no temporary output file is left in the directory');

my $good = File::Spec->catfile($dir, 'nested', 'out.json');
($status, $stderr) = invoke('run', 'examples/rack.sk', '--out', $good);
is($status, 0, 'a writable nested output path still succeeds');
ok(-s $good, 'the output file is written');

done_testing;
