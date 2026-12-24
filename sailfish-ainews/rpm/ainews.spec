Name:       ainews
Summary:    LessWrong and the AI Alignment Forum, whole posts and discussions
Version:    0.1.1
Release:    1
License:    MIT
URL:        https://github.com/VeetAlat/VeetAlat
Source0:    %{name}-%{version}.tar.bz2

Requires:   sailfishsilica-qt5 >= 0.10.9
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Network)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  desktop-file-utils

%description
The two thoughtful AI forums in one Sailfish app, a tab for each:
LessWrong and the AI Alignment Forum. Sort by hot, new, top, active or
curated, read whole posts and their comment threads in the app, search,
and save posts to read offline. Unofficial, not affiliated with either
forum. Made by Valatalo.

%prep
%setup -q -n %{name}-%{version}

%build
%qmake5
%make_build

%install
%qmake5_install
# No debugging symbols: a smaller package.
%{__strip} %{buildroot}%{_bindir}/%{name}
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
* Thu Dec 24 2026 Valatalo - 0.1.1-1
- Fixed "answered with error 400": the forums only take questions labelled
  plain "application/json", and Qt adds a character set to that.

* Thu Dec 24 2026 Valatalo - 0.1.0-1
- First version: LessWrong and the AI Alignment Forum in two tabs, with
  the forums' own sorting, whole posts, comments, search and saved posts.
