Name:       simreader
Summary:    Read and decode the SIM in the phone
Version:    0.1.0
Release:    1
License:    MIT
URL:        https://github.com/VeetAlat/VeetAlat
Source0:    %{name}-%{version}.tar.bz2

Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   ofono
Requires:   dbus
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  pkgconfig(Qt5DBus)
BuildRequires:  desktop-file-utils

%description
A SIM reader for Sailfish OS. It reads the SIM(s) in the phone through
ofono on the D-Bus system bus and shows what the card reports: IMSI,
ICCID, home PLMN (MCC/MNC), service provider, phone number, PIN state,
service numbers, and the serving network. The IMSI and ICCID are decoded
from public numbering standards (country, operator code, subscriber part,
Luhn check) — handy for checking a test SIM programmed for a core-network
simulator.

It is read-only and never sees the Ki: that key never leaves the card.
Writing identifiers (IMSI, Ki, OPc, MSISDN) needs the card's ADM key and
is done on a PC with a USB reader and pySim, on a programmable test SIM.

Made by Valatalo.

%prep
%setup -q -n %{name}-%{version}

%build
%qmake5
%make_build

%install
%qmake5_install
desktop-file-install --delete-original \
    --dir %{buildroot}%{_datadir}/applications \
    %{buildroot}%{_datadir}/applications/*.desktop

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png

%changelog
* Tue Dec 15 2026 Valatalo - 0.1.0-1
- First version: reads the SIM(s) through ofono and decodes the IMSI and
  ICCID (country, MCC/MNC, subscriber part, Luhn check). Read-only. Shows
  the serving network and the modem's D-Bus interfaces, including whether
  an authentication interface is exposed.
