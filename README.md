# Blockchain-Based School Grading System (Sui Move)

## Project Overview

This project is a **decentralized school grading system** implemented in **Sui Move**.  
It models a real-world academic environment where:

- a **school (admin)** manages courses and instructors  
- **students** register and enroll in courses  
- **approved instructors** submit and correct grades  
- all grades are stored in an **append-only, tamper-proof history**

The system is designed with **transparency, auditability, and correctness** in mind, while closely reflecting how grading systems work in real educational institutions.

This project was developed as a **final exam project** and follows all required design patterns, testing practices, and documentation standards.

---

## Motivation & Real-World Relevance

Academic grading systems manage highly sensitive and important data, yet many traditional implementations suffer from:

- limited transparency around grade changes  
- lack of visible correction history  
- strong reliance on centralized, mutable databases  

This project demonstrates how **blockchain-based smart contracts** can improve such systems by:

- enforcing immutability through append-only grade records  
- preserving the full history of grade submissions and corrections  
- explicitly encoding access control rules at the protocol level  

By modeling real academic constraints directly in smart contract logic, the system ensures that:

- grades cannot be changed silently  
- only authorized instructors can submit or correct grades  
- grading actions are fully auditable  

While privacy concerns would typically be handled off-chain in production systems, this project focuses on **correctness, access control, and auditability**, which are key strengths of blockchain-based designs.


---

## Architecture

### Roles

- **Admin (School)**
  - Creates courses
  - Approves instructors
  - Assigns instructors to specific courses

- **Instructor**
  - Can submit and correct grades
  - Only for courses they are assigned to

- **Student**
  - Registers in the system
  - Enrolls in courses
  - Can view their grade history

---

### Core Objects

- **School (shared object)**  
  Holds students, courses, instructor approvals, and enrollments.

- **Gradebook (shared object)**  
  Stores official grades in an append-only structure.

- **Transcript (owned object)**  
  Proof of student registration.

- **AdminCap (owned object)**  
  Grants admin privileges.

---

## Key Design Decisions

- **Append-only grading**  
  Grades are never overwritten. Corrections create new entries.

- **Course-specific instructors**  
  Instructors must be explicitly assigned to each course.

- **Student enrollment required**  
  Grades can only be submitted for enrolled students.

- **Shared Gradebook**  
  Instructors can submit grades without requiring student signatures.

- **Event-driven transparency**  
  All major actions emit on-chain events.

---

## Package Initialization

When the package is published, the `init()` function runs **once** and performs the following actions:

- Creates and **shares** the `School` object
- Creates and **shares** the `Gradebook` object
- Creates and transfers an `AdminCap` to the deployer
- Claims the **Publisher** using the One-Time Witness (OTW) pattern
- Sets up **Display metadata** for:
  - `School`
  - `Transcript`
  - `Gradebook`

---

## Public Function Overview

### Student Functions

- **`register_student`**  
  Registers a student and creates a `Transcript` object.

- **`enroll_in_course`**  
  Enrolls a registered student into an existing course.

---

### Admin Functions

- **`create_course`**  
  Creates a new course with title, ECTS, and a unique course ID.

- **`approve_instructor`**  
  Approves an instructor globally.

- **`revoke_instructor`**  
  Revokes a previously approved instructor.

- **`assign_instructor_to_course`**  
  Assigns an approved instructor to a specific course.

- **`remove_instructor_from_course`**  
  Removes an instructor from a course.

---

### Instructor Functions

- **`submit_grade`**  
  Submits a new grade entry (original grade).  
  Requires:
  - instructor is approved  
  - instructor is assigned to the course  
  - student is registered  
  - student is enrolled  

- **`correct_grade`**  
  Adds a correction entry without removing old grades.  
  The full history remains visible.

---

### Getter Functions

- **`is_student_registered`**
- **`is_student_enrolled`**
- **`is_instructor_approved`**
- **`course_exists`**
- **`get_latest_grade`**
- **`get_grade_history_len`**
- **`get_transcript_student`**

---

## Events Emitted

The system emits events for all important actions:

- **`StudentRegistered`**
- **`CourseCreated`**
- **`InstructorApproved`**
- **`GradeSubmitted`**

These events make the system fully **observable and auditable**.

---

## Error Handling

The project defines **explicit error codes** for all validation failures, including:

- student already registered  
- non-admin access  
- unapproved instructor  
- instructor not assigned to course  
- student not enrolled  
- invalid grades  
- missing grade history  

This ensures:
- predictable failures  
- clean test coverage  
- easier debugging  

---

## Testing Strategy

The test suite includes:

- successful flows (happy paths)
- permission failures
- enrollment validation
- instructor assignment validation
- grade correction logic

All tests must pass for a valid submission.

---

## How to Build

```bash
sui move build

```

## How to Test
```bash
sui move test

```
## How to deploy 

```bash
sui client publish


```

## Testnet Deployment

- **Network:** Sui Testnet
- **Deployer Address:** `0x983fa7fa9e0ad29546e2fb36d370ff97f68ac28783b67b28002a54897a9efbd3`
- **Package ID:** `0x3762e119e29c8b3a83aef22152076210764b80763423ab8abdac181e8fa4e0fd`
- **Publish Tx Digest:** `A1Ti4B9wDnoPTAr2VH9SMJoEcMgN7AHpZVuNgfqPQJvC`

### Explorer Links

- Publish Tx: https://suiscan.xyz/testnet/tx/A1Ti4B9wDnoPTAr2VH9SMJoEcMgN7AHpZVuNgfqPQJvC
- Package: https://suiscan.xyz/testnet/object/0x3762e119e29c8b3a83aef22152076210764b80763423ab8abdac181e8fa4e0fd/tx-blocks
- School (shared): https://suiscan.xyz/testnet/object/0x486ddca865204760c51607a9ff75ce543e099d57ea58e4a616728a69b6d7fd66
- Gradebook (shared): https://suiscan.xyz/testnet/object/0x574e1378cf486cdb61591dcfa762fdde19a3af596e9c2d0148c12e08a332004e

### Example Testnet Calls

> Below are real on-chain calls made after deployment.
> Each transaction can be verified via Sui Explorer and demonstrates a core feature of the system.


1) **create_course**
- **Tx Digest:** `A7q7XeJmq6EYkYs7dKB1eG9owzcQgSGJyKVefL5FZEhj`
- **Explorer:** https://suiscan.xyz/testnet/tx/A7q7XeJmq6EYkYs7dKB1eG9owzcQgSGJyKVefL5FZEhj

2) **approve_instructor**
- **Tx Digest:** `7anKCELVHB2cWzrSySE9aLCD5odpEtrGiYzX9pWmfnBK`
- **Explorer:** https://suiscan.xyz/testnet/tx/7anKCELVHB2cWzrSySE9aLCD5odpEtrGiYzX9pWmfnBK

3) **assign_instructor_to_course**
- **Tx Digest:** `AKSQPf2Jd1akHoepyNyX9739JbqgCajrJoa137GyKeAP`
- **Explorer:** https://suiscan.xyz/testnet/tx/AKSQPf2Jd1akHoepyNyX9739JbqgCajrJoa137GyKeAP

4) **register_student**
- **Tx Digest:** `BPfBJe5p9C5qrL2uTCJx1Y9p3PnnzU2peuhUKKUe4ci8`
- **Explorer:** https://suiscan.xyz/testnet/tx/BPfBJe5p9C5qrL2uTCJx1Y9p3PnnzU2peuhUKKUe4ci8

5) **enroll_in_course**
- **Tx Digest:** `Enhdut3BkjEQ43GGL7c6Jpnxeh8jqDE1Y4jbLs5BVeEg`
- **Explorer:** https://suiscan.xyz/testnet/tx/Enhdut3BkjEQ43GGL7c6Jpnxeh8jqDE1Y4jbLs5BVeEg

6) **submit_grade**
- **Tx Digest:** `EDrVASNVtcDaspEuzENeNDaP6zcNj6z3T4RMFXgdQPWB`
- **Explorer:** https://suiscan.xyz/testnet/tx/EDrVASNVtcDaspEuzENeNDaP6zcNj6z3T4RMFXgdQPWB

