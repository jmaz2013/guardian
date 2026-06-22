import { onDocumentCreated } from "firebase-functions/v2/firestore";
import * as admin from "firebase-admin";

admin.initializeApp();

export const notifyIntrusion = onDocumentCreated("events/{eventId}", async (event) => {
    const snapshot = event.data;
    if (!snapshot) {
        return;
    }

    const data = snapshot.data();
    const videoURL = data.videoURL;

    const payload = {
        notification: {
            title: "Guardian Alert!",
            body: "An intruder has been detected.",
        },
        data: {
            videoURL: videoURL || "",
        }
    };

    // Send to all users or specific topic. Here we send to a topic "security_alerts".
    // The iOS app should subscribe to this topic on login.
    try {
        await admin.messaging().sendToTopic("security_alerts", payload);
        console.log("Notification sent successfully");
    } catch (error) {
        console.error("Error sending notification:", error);
    }
});
