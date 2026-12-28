set -eu
apk add -q --no-cache dovecot dovecot-lmtpd postfix openssl >/dev/null 2>&1
printf 'ada:{PLAIN}pw\nbob:{PLAIN}pw\n' > /etc/dovecot/users
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj /CN=localhost \
  -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1' -keyout /etc/dovecot/k.pem -out /etc/dovecot/c.pem 2>/dev/null
mkdir -p /mail && chown vmail /mail
v=$(dovecot --version | cut -d' ' -f1)
cat > /etc/dovecot/dovecot.conf <<C
dovecot_config_version = $v
dovecot_storage_version = $v
protocols = imap lmtp
listen = *
log_path = /dev/stderr
auth_allow_cleartext = yes
auth_username_format = %{user | username | lower}
ssl = yes
ssl_server_cert_file = /etc/dovecot/c.pem
ssl_server_key_file = /etc/dovecot/k.pem
mail_driver = maildir
mail_home = /mail/%{user | username}
mail_path = ~/Maildir
mail_uid = vmail
mail_gid = $(id -gn vmail)
first_valid_uid = 1
first_valid_gid = 1
passdb passwd-file {
  passwd_file_path = /etc/dovecot/users
}
userdb static {
}
namespace inbox {
  inbox = yes
  separator = /
  mailbox Sent {
    auto = subscribe
    special_use = \Sent
  }
  mailbox Drafts {
    auto = subscribe
    special_use = \Drafts
  }
  mailbox Trash {
    auto = subscribe
    special_use = \Trash
  }
  mailbox Junk {
    auto = subscribe
    special_use = \Junk
  }
}
service lmtp {
  inet_listener lmtp {
    port = 24
  }
}
service auth {
  inet_listener auth {
    port = 12345
  }
}
C
postconf -e 'maillog_file=/dev/stdout' 'myhostname=mail.test.local' 'mydestination=' 'inet_interfaces=all' \
  'virtual_mailbox_domains=test.local' 'virtual_mailbox_maps=inline:{ada@test.local=x,bob@test.local=x}' \
  'virtual_transport=lmtp:inet:127.0.0.1:24' 'smtpd_sasl_type=dovecot' 'smtpd_sasl_path=inet:127.0.0.1:12345' \
  'smtpd_sasl_auth_enable=yes' 'smtpd_relay_restrictions=permit_sasl_authenticated,reject_unauth_destination' \
  'smtpd_recipient_restrictions=permit_sasl_authenticated,reject' 'message_size_limit=30000000'
printf '587 inet n - n - - smtpd\n' >> /etc/postfix/master.cf
newaliases 2>/dev/null || true
dovecot
postfix start
echo READY
exec sleep infinity
