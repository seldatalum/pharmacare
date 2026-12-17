const axios = require('axios');

const checkInteractions = async (newMedName, existingMeds) => {
    try {
        // OpenFDA API sorgusu
        const url = `https://api.fda.gov/drug/label.json?search=drug_interactions:"${encodeURIComponent(newMedName)}"&limit=5`;
        const response = await axios.get(url, { timeout: 8000 });
        
        if (!response.data.results || response.data.results.length === 0) {
            return { hasInteraction: false, warnings: [] };
        }

        const drugLabels = response.data.results;
        let foundWarnings = [];

        existingMeds.forEach(existingMed => {
            drugLabels.forEach(label => {
                if (label.drug_interactions) {
                    const interactionText = label.drug_interactions[0].toLowerCase();
                    if (interactionText.includes(existingMed.toLowerCase())) {
                        foundWarnings.push({
                            medication: existingMed,
                            description: `⚠️ ${newMedName} ile ${existingMed} arasında etkileşim riski saptandı.`
                        });
                    }
                }
            });
        });

        return { hasInteraction: foundWarnings.length > 0, warnings: foundWarnings };
    } catch (error) {
        if (error.response && error.response.status === 404) {
            return { hasInteraction: false, warnings: [] };
        }
        throw error;
    }
};

module.exports = { checkInteractions };