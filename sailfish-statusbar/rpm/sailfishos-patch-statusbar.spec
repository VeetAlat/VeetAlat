Name:       sailfishos-patch-statusbar
Summary:    StatusBar: a black bar with the time and status over the notch
Version:    0.3.1
Release:    1
BuildArch:  noarch
License:    MIT
URL:        https://github.com/VeetAlat/VeetAlat
Source0:    %{name}-%{version}.tar.bz2

Requires:   patchmanager
Requires:   lipstick-jolla-home-qt5

%description
A Patchmanager patch for Sailfish OS phones with a notch. With the phone
upright, a black bar covers the notch, in apps and on the home screen.
Left of the notch it shows the time and a compact battery (the percentage
inside it); right of it, the home screen's own status icons (Bluetooth,
Wi-Fi, mobile signal...), like the bar Android apps get. On the home
screen it takes the place of the home screen's own status bar.

The patch adds one Loader to each of two home screen files (AppLayer.qml
for apps, HomeLayer.qml for the home screen): they load the bar from this
package's own folder, so if the bar fails to load on some Sailfish
version, everything still works, just without it.

Apply it in Settings -> Patchmanager. Made by Valatalo.

%prep
%setup -q -n %{name}-%{version}

%build

%install
mkdir -p %{buildroot}%{_datadir}/patchmanager/patches/%{name}
cp patch/patch.json patch/unified_diff.patch %{buildroot}%{_datadir}/patchmanager/patches/%{name}/
mkdir -p %{buildroot}%{_datadir}/%{name}
cp qml/*.qml %{buildroot}%{_datadir}/%{name}/

%pre
# On an update, the old version comes off first, with its own diff. Apply
# the new one in Patchmanager afterwards.
if [ $1 -gt 1 ] && [ -x /usr/sbin/patchmanager ]; then
    /usr/sbin/patchmanager -u %{name} || true
fi

%preun
# Take the patch off before its files go.
if [ $1 -eq 0 ] && [ -x /usr/sbin/patchmanager ]; then
    /usr/sbin/patchmanager -u %{name} || true
fi

%files
%defattr(-,root,root,-)
%{_datadir}/patchmanager/patches/%{name}
%{_datadir}/%{name}

%changelog
* Tue Dec 22 2026 Valatalo - 0.3.1-1
- On the home screen, the bar slides down with the home screen's own
  status bar when you pull the app switcher or the events view down, so
  their pull-down menus (close mode's "Close all") show above it again
  instead of hiding behind it.

* Tue Dec 22 2026 Valatalo - 0.3.0-1
- The bar on the home screen too, in place of the home screen's own
  status bar (which only fades out, so everything laid out by it stays
  put, and a tap there still hints the top menu). As on the 2026 Jolla
  Phone, Sailfish OS 5.2; the diff also applies to 4.6's home screen.
- An update takes the old version off first: apply it again afterwards.

* Thu Nov 12 2026 Valatalo - 0.2.0-1
- The bar from VeetPatched 0.3.0, as tested on the Jolla Phone: the clock
  and a compact battery left of the notch, the home screen's status icons
  right of it, no overlap. The battery's numbers come from the first
  source that works (MCE, Sailfish's battery indicator, the system
  settings).
- The diff only needs the file's last two lines to match, so it applies
  to Sailfish 4.6 and 5.2 alike.

* Thu Nov 12 2026 Valatalo - 0.1.0-1
- First version: a black bar over the notch in apps, with the time and
  the status icons. Built against Sailfish OS 4.6's home screen.
