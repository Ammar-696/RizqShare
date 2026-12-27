const {
  initializeTestEnvironment,
  assertFails,
} = require("@firebase/rules-unit-testing");
const {
  doc,
  setDoc,
  getDoc,
  updateDoc,
  writeBatch,deleteField,
  serverTimestamp,
  setLogLevel,
} = require("firebase/firestore");
const fs = require("node:fs");
(async () => {
  setLogLevel("silent");
  const env = await initializeTestEnvironment({
    projectId: "demo-rizqshare",
    firestore: {
      host: "127.0.0.1",
      port: 8188,
      rules: fs.readFileSync("firestore.spark.rules", "utf8"),
    },
  });
  try {
    await env.clearFirestore();
    const db = (u) => env.authenticatedContext(u).firestore();
    const donor = db("donor"),
      recipient = db("recipient"),
      other = db("other");
    const listing = (d) => doc(d, "foods/meal");
    const secret = (d) => doc(d, "pickupPins/meal");
    await assertFails(
      getDoc(listing(env.unauthenticatedContext().firestore())),
    );
    await assertFails(
      setDoc(doc(other, "users/other"), { role: "Admin", name: "Test" }),
    );
    for (const [d, id, role] of [
      [donor, "donor", "Donor"],
      [recipient, "recipient", "Member"],
      [other, "other", "Recipient"],
    ]) {
      await getDoc(doc(d, "users", id));
      await setDoc(doc(d, "users", id), { name: id, role });
    }
    for(const [d,id] of [[donor,'donor'],[recipient,'recipient']]){
      const note=doc(d,'feedback/'+id);
      await setDoc(note,{text:'Test feedback',author:id});
      await assertFails(getDoc(note));
    }
    console.log('PASS donor and recipient feedback');
    await assertFails(getDoc(doc(recipient, "users/donor")));
    await updateDoc(doc(donor, "users/donor"), {
      name: "Test",
      phone: "",
      address: "",
    });
    await assertFails(updateDoc(doc(donor, "users/donor"), { role: "Admin" }));
    await setDoc(listing(donor), {
      id: "meal",
      owner: "donor",
      created: serverTimestamp(),
      name: "Rice",
      status: "Available",
      category: "Meals",
      description: "Food",
      tags: ["Halal"],
      lat: 33,
      lng: 73,
      address: "Market",
      count: 2,
      end: Date.now() + 3600000,
    });
    await updateDoc(listing(donor), { count: 3 });
    await assertFails(updateDoc(listing(recipient), { count: 1 }));
    console.log("PASS profiles, privacy, role protection, post and edit");
    function claim(d, id) {
      const b = writeBatch(d);
      b.update(listing(d), { recipient: id, reservedAt: serverTimestamp(), status: "Claimed" });
      b.set(secret(d), { recipient: id, pin: "1234" });
      return b.commit();
    }
    await assertFails(claim(donor, "donor"));
    await claim(recipient, "recipient");
    await assertFails(claim(other, "other"));
    await assertFails(getDoc(secret(other)));
    await assertFails(getDoc(secret(donor)));
    await getDoc(secret(recipient));
    const contact=(d)=>doc(d,'foods/meal/contacts/recipient');
    const reservedAt=(await getDoc(listing(recipient))).data().reservedAt;
    await setDoc(contact(recipient),{phone:'03001234567',reservedAt});
    await getDoc(contact(donor));
    await assertFails(getDoc(contact(other)));
    function cancel(d){
      const b=writeBatch(d);
      b.update(listing(d),{status:'Available',recipient:deleteField(),reservedAt:deleteField()});
      b.delete(secret(d));
      return b.commit();
    }
    await assertFails(cancel(donor));
    await cancel(recipient);
    console.log('PASS recipient cancellation');
    await assertFails(getDoc(contact(donor)));
    await claim(recipient,'recipient');
    await assertFails(getDoc(contact(donor)));
    console.log('PASS contact isolation across reservations');
    function complete(data) {
      const b = writeBatch(donor);
      b.update(secret(donor), data);
      b.update(listing(donor), { status: "Completed" });
      return b.commit();
    }
    await assertFails(updateDoc(listing(donor), { status: "Completed" }));
    await assertFails(complete({ proof: "5678" }));
    await complete({ proof: "1234" });
    await assertFails(getDoc(secret(recipient)));
    const reverse = (d) => doc(d,'foods/reverse');
    await setDoc(reverse(recipient), {...(await getDoc(listing(recipient))).data(),
      id:'reverse',owner:'recipient',created:serverTimestamp(),status:'Available',
      recipient:deleteField(),reservedAt:deleteField()},{merge:true});
    await assertFails(claim(donor,'donor'));
    const reverseClaim=writeBatch(donor);
    reverseClaim.update(reverse(donor),{recipient:'donor',reservedAt:serverTimestamp(),status:'Claimed'});
    reverseClaim.set(doc(donor,'pickupPins/reverse'),{recipient:'donor',pin:'2345'});
    await reverseClaim.commit();
    console.log('PASS member posts after receiving and existing donor can receive');
    console.log("PASS atomic claim, PIN privacy, wrong PIN, correct handoff");
  } finally {
    await env.cleanup();
  }
})().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
