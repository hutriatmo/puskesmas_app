# Guide: Mengirim FCM Notifikasi ke Aplikasi Puskesmas

## Overview
Aplikasi sekarang mendukung 3 jenis notifikasi push dengan auto-navigation:

1. **Gejala Dikonfirmasi** - navigasi ke Riwayat (tab Gejala)
2. **Diagnosa Selesai** - navigasi ke Riwayat (tab Diagnosa)
3. **Resep Obat Siap** - navigasi ke Halaman Beranda (Obat)

---

## Format Notifikasi FCM

### 1. Gejala Sudah Dikonfirmasi Petugas
**Message Type:** `gejala_confirmed`

```json
{
  "notification": {
    "title": "Gejala Dikonfirmasi",
    "body": "Status gejalamu sudah dikonfirmasi oleh petugas!"
  },
  "data": {
    "type": "gejala_confirmed",
    "user_id": "123",
    "timestamp": "2025-11-17T10:30:00Z"
  },
  "android": {
    "priority": "high"
  },
  "apns": {
    "headers": {
      "apns-priority": "10"
    }
  }
}
```

**Pesan yang Ditampilkan:**
```
📬 Status gejalamu sudah dikonfirmasi oleh petugas!
```

**Navigasi:**
- Membuka Halaman Riwayat
- Menampilkan tab "Gejala"

---

### 2. Diagnosa Sudah Jadi
**Message Type:** `diagnosa_ready`

```json
{
  "notification": {
    "title": "Diagnosa Selesai",
    "body": "Hasil Diagnosamu sudah jadi!"
  },
  "data": {
    "type": "diagnosa_ready",
    "user_id": "123",
    "diagnosa_id": "DG-789",
    "timestamp": "2025-11-17T10:35:00Z"
  },
  "android": {
    "priority": "high"
  },
  "apns": {
    "headers": {
      "apns-priority": "10"
    }
  }
}
```

**Pesan yang Ditampilkan:**
```
📬 Hasil Diagnosamu sudah jadi!
```

**Navigasi:**
- Membuka Halaman Riwayat
- Menampilkan tab "Diagnosa"

---

### 3. Resep Obat Siap Diambil
**Message Type:** `resep_ready`

```json
{
  "notification": {
    "title": "Obat Siap",
    "body": "Obatmu sudah jadi silahkan diambil!"
  },
  "data": {
    "type": "resep_ready",
    "user_id": "123",
    "resep_id": "RP-456",
    "timestamp": "2025-11-17T10:40:00Z"
  },
  "android": {
    "priority": "high"
  },
  "apns": {
    "headers": {
      "apns-priority": "10"
    }
  }
}
```

**Pesan yang Ditampilkan:**
```
📬 Obatmu sudah jadi silahkan diambil!
```

**Navigasi:**
- Membuka Halaman Beranda (Obat)
- Menampilkan daftar obat yang tersedia

---

## Cara Mengirim dari Backend

### Menggunakan Firebase Admin SDK (Node.js / Python)

#### Node.js
```javascript
const admin = require('firebase-admin');

const message = {
  notification: {
    title: 'Gejala Dikonfirmasi',
    body: 'Status gejalamu sudah dikonfirmasi oleh petugas!'
  },
  data: {
    type: 'gejala_confirmed',
    user_id: '123'
  },
  android: {
    priority: 'high'
  },
  apns: {
    headers: {
      'apns-priority': '10'
    }
  },
  token: fcmToken // FCM token dari aplikasi
};

admin.messaging().send(message)
  .then(response => {
    console.log('Notifikasi terkirim:', response);
  })
  .catch(error => {
    console.error('Error mengirim notifikasi:', error);
  });
```

#### Python
```python
from firebase_admin import messaging

message = messaging.Message(
    notification=messaging.Notification(
        title='Gejala Dikonfirmasi',
        body='Status gejalamu sudah dikonfirmasi oleh petugas!',
    ),
    data={
        'type': 'gejala_confirmed',
        'user_id': '123',
    },
    android=messaging.AndroidConfig(
        priority='high',
    ),
    apns=messaging.APNSConfig(
        headers={'apns-priority': '10'},
    ),
    token=fcm_token,  # FCM token dari aplikasi
)

response = messaging.send(message)
print(f'Notifikasi terkirim: {response}')
```

#### cURL / REST API
```bash
curl -X POST https://fcm.googleapis.com/v1/projects/fcm-puskesmas-asemrowo/messages:send \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $(gcloud auth application-default print-access-token)" \
  -d '{
    "message": {
      "token": "FCM_TOKEN_HERE",
      "notification": {
        "title": "Gejala Dikonfirmasi",
        "body": "Status gejalamu sudah dikonfirmasi oleh petugas!"
      },
      "data": {
        "type": "gejala_confirmed",
        "user_id": "123"
      },
      "android": {
        "priority": "high"
      },
      "apns": {
        "headers": {
          "apns-priority": "10"
        }
      }
    }
  }'
```

---

## Mendapatkan FCM Token dari Aplikasi

FCM token dikirimkan ke API Backend saat login atau registrasi. Backend harus menyimpan token ini di database user.

**Contoh di aplikasi:**
```dart
// Dapatkan FCM token
final fcmToken = FcmService().fcmToken;
print('FCM Token: $fcmToken');

// Kirim ke backend saat login/register
await ApiService().updateFcmToken(fcmToken);
```

---

## Testing Notifikasi

### Menggunakan Firebase Console
1. Buka [Firebase Console](https://console.firebase.google.com/)
2. Pilih Project `fcm-puskesmas-asemrowo`
3. Pergi ke **Messaging** (Cloud Messaging)
4. Klik **New Campaign**
5. Pilih **Send test message**
6. Input FCM Token dari device/emulator
7. Klik **Send**

### Menggunakan Backend Test Script
Buat test script di backend untuk mengirim notifikasi ke device tertentu.

---

## Troubleshooting

### Notifikasi tidak diterima
1. ✅ Pastikan FCM token sudah tersimpan di device
2. ✅ Verifikasi FCM token di database backend
3. ✅ Pastikan Firebase project ID benar: `fcm-puskesmas-asemrowo`
4. ✅ Check Android app package: `com.example.puskesmas_app`
5. ✅ Pastikan app tidak di-kill atau dalam battery optimization

### Navigasi tidak berfungsi
1. ✅ Pastikan `navigatorKey` sudah diset di `main.dart`
2. ✅ Verifikasi format `data.type` sesuai yang didefinisikan
3. ✅ Check app logs: `flutter run -v | grep "Navigation"`

### Data tidak terlihat
1. ✅ Pastikan `data` field dalam format JSON
2. ✅ Verifikasi key-value pairs dalam `data`
3. ✅ Check logs untuk payload yang diterima

---

## Format Notifikasi Lainnya (Opsional)

Berikut adalah notifikasi tambahan yang support di aplikasi:

### Reminder Minum Obat
```json
{
  "notification": {
    "title": "Waktu Minum Obat",
    "body": "Saatnya minum obat kamu!"
  },
  "data": {
    "type": "reminder_obat"
  }
}
```

### Cek Efek Samping (Navigasi ke Form)
```json
{
  "notification": {
    "title": "Lapor Keluhan",
    "body": "Ada efek samping? Laporkan sekarang!"
  },
  "data": {
    "type": "cek_efek_samping"
  }
}
```

---

## Implementasi di Backend (Pseudo-code)

```python
# Ketika petugas konfirmasi gejala
@app.route('/api/gejala/<gejala_id>/confirm', methods=['POST'])
def confirm_gejala(gejala_id):
    gejala = Gejala.query.get(gejala_id)
    user = gejala.user
    
    # Update status gejala
    gejala.status = 'confirmed'
    db.session.commit()
    
    # Kirim notifikasi ke user
    send_fcm_notification(
        user.fcm_token,
        title='Gejala Dikonfirmasi',
        body='Status gejalamu sudah dikonfirmasi oleh petugas!',
        data={'type': 'gejala_confirmed', 'user_id': user.id}
    )
    
    return jsonify({'status': 'success'})
```

---

## Catatan Penting

- **Priority**: Selalu set `priority: 'high'` untuk notifikasi penting agar langsung diterima
- **Token Refresh**: Implementasi update FCM token saat token refresh (app sudah handle ini)
- **Timezone**: Gunakan ISO 8601 format untuk timestamp (`2025-11-17T10:30:00Z`)
- **Testing**: Test di emulator dan real device untuk memastikan behavior konsisten

---

**Terakhir diupdate:** 17 Nov 2025
