use strict;
use warnings;
use Test::More;
use FindBin;
use File::Copy qw(copy);
use File::Find qw(find);
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use File::Basename qw(dirname);
use lib "$FindBin::Bin/../lib";
use Skein::Util qw(read_text write_text);

my $root = "$FindBin::Bin/..";
my $tmp = tempdir(CLEANUP => 1);
for my $file ('tools/package.pl') {
    make_path(dirname("$tmp/$file"));
    copy("$root/$file", "$tmp/$file") or die "copy $file: $!";
}
find({no_chdir => 1, wanted => sub {
    my $from = $File::Find::name;
    return unless -f $from;
    my $file = substr($from, length($root) + 1);
    make_path(dirname("$tmp/$file"));
    copy($from, "$tmp/$file") or die "copy $file: $!";
}}, "$root/lib");
write_text("$tmp/evidence/acceptance.json", "{}\n");

sub package_output {
    open my $child, '-|', $^X, "$tmp/tools/package.pl", @_ or die "start packager: $!";
    my $stdout = do { local $/; <$child> } // '';
    close $child;
    return ($?, $stdout);
}

my ($status) = package_output('--manifest');
is($status, 0, 'explicit update creates the inventory');
my $manifest = read_text("$tmp/MANIFEST");
write_text("$tmp/README.md", "Unlisted source metadata\n");
my $output;
{
    # Capture the real packager's stderr as well as stdout on all platforms.
    open my $errors, '>', "$tmp/errors.log" or die "open error log: $!";
    open my $saved, '>&', \*STDERR or die "duplicate stderr: $!";
    open STDERR, '>&', $errors or die "redirect stderr: $!";
    ($status, $output) = package_output();
    open STDERR, '>&', $saved or die "restore stderr: $!";
    close $errors;
}
isnt($status, 0, 'packaging refuses a stale manifest');
like(read_text("$tmp/errors.log"), qr/MANIFEST is out of date/, 'describes the cause');
is(read_text("$tmp/MANIFEST"), $manifest, 'packaging does not mutate the sealed source');
ok(!-d "$tmp/.runtime", 'stale manifest does not stage a release');
($status) = package_output('--manifest');
is($status, 0, 'manifest can be explicitly refreshed');
my $refreshed = read_text("$tmp/MANIFEST");
like($refreshed, qr/^README\.md$/m, 'new source is listed');
($status, $output) = package_output();
is($status, 0, 'packaging succeeds with the refreshed manifest');
like($output, qr/Verified release archive/, 'normal archive verification ran');
is(read_text("$tmp/MANIFEST"), $refreshed, 'successful packaging also leaves source alone');

done_testing;
