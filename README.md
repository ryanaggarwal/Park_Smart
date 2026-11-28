# 🚗 Smart Park App

A user-friendly parking management mobile application designed to simplify the process of finding, booking, and paying for parking slots. The app offers a clean and intuitive interface with useful features like booking history, dark mode, real-time updates, and secure payment integration.

---

## 📱 Features

- 🔍 Browse available parking slots with real-time availability  
- 🗓️ Book slots for specific dates and time ranges  
- 📄 View booking details before confirmation  
- 💳 Make secure payments via Razorpay  
- 🧾 View booking history  
- ⚙️ Customize app settings  
- 🌙 Dark mode for comfortable nighttime use  
- 🔐 Firebase Authentication & Realtime Database integration  

---

## 📸 App Screenshots

Below are screenshots demonstrating the app's user interface and backend integration.

### 🔐 Login Page  
Secure login screen using Firebase Authentication.

![Login](assets/screenshots/login.jpg)

### 🏠 Home Page  
The main landing screen where users can quickly access core features and navigation.

![Home](assets/screenshots/home.jpg)

### ☰ Navigation Menu  
Sidebar drawer with shortcuts to Settings, About Us, and Logout.

![Navigation Menu](assets/screenshots/navigation_menu.jpg)

### 🗓️ Booking Slots  
Shows available parking slots based on date/time and current availability.

![Booking Slots](assets/screenshots/booking_slots.jpg)

### 📄 Booking Details  
Displays the slot selected, timings, and other details for confirmation.

![Booking Details](assets/screenshots/booking_details.jpg)

### 💳 Payment  
Seamless in-app payment integration using Razorpay gateway.

![Payment](assets/screenshots/payment.jpg)

### 🧾 Booking History  
List of previously booked slots with dates, times, and slot IDs.

![History](assets/screenshots/booking_history.jpg)

### ⚙️ Settings  
Lets users manage preferences like notifications, theme, and more.

![Settings](assets/screenshots/settings.jpg)

### 🌙 Dark Mode  
Dark mode UI for a better experience in low-light environments.

![Dark Mode](assets/screenshots/dark_mode.jpg)

---

## 🔄 Firebase Realtime Database

Smart Park uses Firebase Realtime Database to manage and sync parking-related data in real-time across all users and sessions. This includes storing user profiles, booking details, and live slot availability.

![Realtime Database](assets/screenshots/db1.png)
![Realtime Database](assets/screenshots/db2.png)
![Realtime Database](assets/screenshots/db3.png)

## IoT occupancy prototype

See [iot/README.md](iot/README.md) for the Raspberry Pi optical-sensor bridge, authenticated Firebase REST integration, setup, tests, and validation limitations. Physical hardware and live deployment remain unverified.
