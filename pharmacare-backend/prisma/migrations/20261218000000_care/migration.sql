-- AlterTable
ALTER TABLE "Medication" ADD COLUMN     "category" TEXT NOT NULL DEFAULT 'Genel',
ADD COLUMN     "refill" BOOLEAN NOT NULL DEFAULT false;

-- AlterTable
ALTER TABLE "Reminder" ADD COLUMN     "endDay" TEXT,
ADD COLUMN     "intervalDays" INTEGER NOT NULL DEFAULT 1,
ADD COLUMN     "repeatAfter" INTEGER NOT NULL DEFAULT 10,
ADD COLUMN     "startDay" TEXT;

-- AlterTable
ALTER TABLE "DoseLog" ADD COLUMN     "amount" INTEGER,
ADD COLUMN     "day" TEXT,
ADD COLUMN     "snoozeUntil" TIMESTAMP(3);

-- CreateTable
CREATE TABLE "CareLink" (
    "id" SERIAL NOT NULL,
    "ownerId" INTEGER NOT NULL,
    "viewerId" INTEGER,
    "familyId" INTEGER,
    "invite" TEXT,
    "expires" TIMESTAMP(3) NOT NULL,
    "approved" BOOLEAN NOT NULL DEFAULT false,
    "alerts" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "CareLink_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "CareLink_invite_key" ON "CareLink"("invite");

-- CreateIndex
CREATE INDEX "CareLink_ownerId_idx" ON "CareLink"("ownerId");

-- CreateIndex
CREATE INDEX "CareLink_viewerId_idx" ON "CareLink"("viewerId");

-- CreateIndex
CREATE UNIQUE INDEX "DoseLog_reminderId_day_key" ON "DoseLog"("reminderId", "day");

-- AddForeignKey
ALTER TABLE "CareLink" ADD CONSTRAINT "CareLink_ownerId_fkey" FOREIGN KEY ("ownerId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CareLink" ADD CONSTRAINT "CareLink_viewerId_fkey" FOREIGN KEY ("viewerId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CareLink" ADD CONSTRAINT "CareLink_familyId_fkey" FOREIGN KEY ("familyId") REFERENCES "FamilyMember"("id") ON DELETE CASCADE ON UPDATE CASCADE;
