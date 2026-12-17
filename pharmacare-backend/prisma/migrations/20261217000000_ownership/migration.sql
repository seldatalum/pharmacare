BEGIN;
-- DropForeignKey
ALTER TABLE "DoseLog" DROP CONSTRAINT "DoseLog_reminderId_fkey";

-- DropForeignKey
ALTER TABLE "FamilyMember" DROP CONSTRAINT "FamilyMember_userId_fkey";

-- DropForeignKey
ALTER TABLE "Reminder" DROP CONSTRAINT "Reminder_userMedId_fkey";

-- DropForeignKey
ALTER TABLE "UserMedication" DROP CONSTRAINT "UserMedication_familyMemberId_fkey";

-- DropForeignKey
ALTER TABLE "UserMedication" DROP CONSTRAINT "UserMedication_medicationId_fkey";

-- AlterTable
ALTER TABLE "FamilyMember" ALTER COLUMN "userId" DROP NOT NULL;

-- AlterTable
ALTER TABLE "Medication" 
ADD COLUMN     "description" TEXT,
ALTER COLUMN "form" DROP DEFAULT;

-- AlterTable
ALTER TABLE "UserMedication" ADD COLUMN     "userId" INTEGER,
ALTER COLUMN "familyMemberId" DROP NOT NULL;
UPDATE "UserMedication" AS m SET "userId" = f."userId" FROM "FamilyMember" AS f WHERE f.id = m."familyMemberId";
ALTER TABLE "UserMedication" ALTER COLUMN "userId" SET NOT NULL;

-- AddForeignKey
ALTER TABLE "FamilyMember" ADD CONSTRAINT "FamilyMember_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "UserMedication" ADD CONSTRAINT "UserMedication_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "UserMedication" ADD CONSTRAINT "UserMedication_familyMemberId_fkey" FOREIGN KEY ("familyMemberId") REFERENCES "FamilyMember"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "UserMedication" ADD CONSTRAINT "UserMedication_medicationId_fkey" FOREIGN KEY ("medicationId") REFERENCES "Medication"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Reminder" ADD CONSTRAINT "Reminder_userMedId_fkey" FOREIGN KEY ("userMedId") REFERENCES "UserMedication"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "DoseLog" ADD CONSTRAINT "DoseLog_reminderId_fkey" FOREIGN KEY ("reminderId") REFERENCES "Reminder"("id") ON DELETE CASCADE ON UPDATE CASCADE;

COMMIT;
