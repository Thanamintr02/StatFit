# StatFit
แอปพลิเคชันติดตามสุขภาพและคำนวณพลังงานบน Android ที่รวม BMI, BMR, TDEE, ระบบสแกนแคลอรีอาหารจากภาพ และตารางออกกำลังกายไว้ในแอปเดียว (พร้อมวางโครงสร้างต่อยอดสู่ตลาดเทรนเนอร์ตามพื้นที่ในอนาคต)

![หน้าหลัก StatFit](screenshot.png)

<img width="444" height="790" alt="Screenshot" src="https://github.com/user-attachments/assets/d4a1cd4a-a322-4bf6-8b54-00d0298de1b0" />

## เทคโนโลยี
Flutter · Dart · Riverpod · Node.js · Express · PostgreSQL · fl_chart · image_picker · dio

## วิธีรัน
1. เปิดโหมดนักพัฒนา (Developer Options) และเปิด USB Debugging บนเครื่อง Android แล้วเสียบสายเข้ากับคอมพิวเตอร์
2. โคลนโปรเจกต์ใน Android Studio แล้วรัน `flutter pub get` เพื่อติดตั้งแพ็กเกจทั้งหมด
3. Build และติดตั้งลงเครื่อง Android จริงด้วย `flutter run` หรือ `flutter build apk --release` แล้วติดตั้งไฟล์ APK บนเครื่อง

## บทบาทของฉัน (ธนมินทร์ เปลี่ยนพร้อม · ทีม 2 คน)
พัฒนาแอป Flutter บน Android ครบทุกหน้าจอ (Home, BMI, BMR, TDEE, Workout Planner, AI Calorie Scanner, History) เชื่อมต่อ State ของค่า TDEE ให้ซิงก์กับกราฟบนหน้าแรก รวมถึงวางโครงสร้าง API และฐานข้อมูล

## Demo
แปะลิงก์วิดีโอสาธิต (1 นาที) หรือลิงก์ไฟล์ APK/Google Drive ที่นี่

https://drive.google.com/file/d/1ObNZqgmixTJ7uRV2CAlas51XyuLwUrbp/view?usp=drive_link
